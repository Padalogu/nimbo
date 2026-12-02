import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// =============================================================================
// NIMBO MONITOR · APLICACIÓN NATIVA DE TELEMETRÍA Y PROCESOS (Cero #hex · Cero polling en reposo)
// =============================================================================
FloatingWindow {
    id: monitorWin

    required property var theme
    property bool standaloneMode: false
    readonly property bool isOpen: standaloneMode ? true : Boolean(theme && theme.monitorAppOpen && !theme.sessionLocked)

    signal requestStandaloneQuit()

    visible: isOpen
    title: "Nimbo Monitor"
    implicitWidth: 1180
    implicitHeight: 760
    minimumSize: Qt.size(860, 540)
    color: theme ? theme.surfaceBase : "transparent"

    onClosed: {
        if (standaloneMode) {
            requestStandaloneQuit();
        } else if (theme && typeof theme.closeMonitorApp === "function") {
            theme.closeMonitorApp();
        }
    }

    onVisibleChanged: {
        if (visible) {
            killConfirmPid = -1;
            streamErrorText = "";
            rebuildOpenAppsList();
            Qt.callLater(function() {
                rootScope.forceActiveFocus();
                cpuHistoryCanvas.requestPaint();
                netHistoryCanvas.requestPaint();
            });
        } else {
            killConfirmTimer.stop();
            killConfirmPid = -1;
            clearScrollHold();
        }
    }

    // =========================================================================
    // TOKENS REACTIVOS NIMBO (Exclusivamente theme.* + Qt.rgba)
    // =========================================================================
    readonly property color cBase: theme ? theme.surfaceBase : Qt.rgba(0.08, 0.09, 0.11, 1.0)
    readonly property color cBar: theme ? theme.surfaceBar : Qt.rgba(0.12, 0.14, 0.16, 1.0)
    readonly property color cCard: theme ? theme.surfaceCard : Qt.rgba(0.15, 0.17, 0.20, 1.0)
    readonly property color cElevated: theme ? theme.surfaceElevated : Qt.rgba(0.19, 0.22, 0.25, 1.0)
    readonly property color cMuted: theme ? theme.surfaceMuted : Qt.rgba(0.11, 0.13, 0.15, 1.0)
    readonly property color cBorder: theme ? theme.borderSubtle : Qt.rgba(0.24, 0.27, 0.31, 1.0)
    readonly property color cText: theme ? theme.textPrimary : Qt.rgba(0.94, 0.94, 0.92, 1.0)
    readonly property color cTextSec: theme ? theme.textSecondary : Qt.rgba(0.68, 0.68, 0.66, 1.0)
    readonly property color cTextMuted: theme ? theme.textMuted : Qt.rgba(0.48, 0.48, 0.46, 1.0)
    readonly property color cAccent: theme ? theme.accent : Qt.rgba(0.96, 0.18, 0.24, 1.0)
    readonly property color cAccentLight: theme ? theme.accentLight : Qt.rgba(0.98, 0.42, 0.46, 1.0)
    readonly property color cAccentSoft: theme ? theme.accentSoft : Qt.rgba(0.24, 0.12, 0.14, 1.0)
    readonly property color cDanger: theme ? theme.statusDanger : Qt.rgba(0.88, 0.42, 0.46, 1.0)
    readonly property color cPureWhite: theme ? theme.pureWhite : Qt.rgba(1.0, 1.0, 1.0, 1.0)
    readonly property color cCanvasDeep: theme ? theme.canvasDeep : Qt.rgba(0.08, 0.09, 0.11, 1.0)
    readonly property string fBrand: theme ? theme.fontBrand : "Manrope"
    readonly property string fUI: theme ? theme.fontUI : "Inter"
    readonly property string fMono: theme ? theme.fontMono : "JetBrains Mono"
    readonly property real cardRadius: theme ? Math.min(18, Math.max(8, theme.windowRadius * 0.5)) : 14

    // =========================================================================
    // ESTADO DE TELEMETRÍA Y CONTROL
    // =========================================================================
    property string viewMode: "all"       // "all" | "apps" | "procs" | "silicon" | "opt"
    property int pollMs: 1000             // 1000 | 1500 | 3000
    property string sortBy: "cpu"         // "cpu" | "rss" | "pid" | "name" (para nimbo monitor stream)
    property string uiSortKey: "cpu"      // "cpu" | "rss" | "pid" | "name" | "threads" | "state"
    property bool uiSortDesc: true
    property bool paused: false
    property string searchQuery: ""
    property bool _streamRestarting: false
    property int frameCount: 0
    property string streamErrorText: ""

    // Métricas del sistema (actualizadas por frame JSON de nimbo monitor stream)
    property string hostStr: (theme && theme.userHost) ? theme.userHost : "localhost"
    property string kernelStr: (theme && theme.kernelVersion) ? theme.kernelVersion : ""
    property string cpuModel: (theme && theme.cpuModel) ? theme.cpuModel : "CPU"
    property int cpuThreads: (theme && theme.cpuThreads) ? theme.cpuThreads : 0
    property real cpuUsagePct: 0.0
    property real cpuFreqMhz: 0.0
    property var loadAvg: [0.0, 0.0, 0.0]
    property real uptimeSecs: 0.0
    property var perCorePct: []
    property var cpuTempC: null
    property var packagePowerWatts: null
    property var fansList: []

    property real memTotalMib: 0.0
    property real memUsedMib: 0.0
    property real memAvailMib: 0.0
    property real memCachedMib: 0.0
    property real memPct: 0.0
    property real swapTotalMib: 0.0
    property real swapUsedMib: 0.0
    property real swapPct: 0.0

    property string igpuModel: "iGPU"
    property real gpuUsagePct: 0.0
    property var gpuTempC: null
    property bool dgpuPresent: false
    property string dgpuName: ""
    property string dgpuPowerState: "unknown"
    property real dgpuUsagePct: 0.0
    property var dgpuTempC: null
    property real dgpuVramUsedMib: 0.0
    property var dgpuVramTotalMib: null
    property var dgpuPowerWatts: null

    property real diskReadKibs: 0.0
    property real diskWriteKibs: 0.0
    property var nvmeTempC: null
    property var disksList: []

    property real netRxKibs: 0.0
    property real netTxKibs: 0.0
    property real netRxTotalMib: 0.0
    property real netTxTotalMib: 0.0
    property string activeIface: ""

    property int totalProcesses: 0
    property int runningProcesses: 0
    property var rawProcesses: []

    // Historiales de 60 puntos para Canvas
    property var cpuHistory: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property var rxHistory: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property var txHistory: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]

    // Estado de selección, confirmación de señales y toast
    property int selectedPid: -1
    property var selectedProcess: null
    property var selectedProcessWindow: null
    property int killConfirmPid: -1

    property bool toastVisible: false
    property bool toastIsError: false
    property string toastText: ""

    property var openAppsList: []
    property int openAppsTotalCount: 0
    property var _pidWindowMap: ({})
    property var _keyWindowMap: ({})

    // Diagnóstico PSI + optimización inteligente asistida bajo demanda
    property bool psiSupported: true
    property real psiCpuSome10: 0.0
    property real psiCpuSome60: 0.0
    property real psiCpuFull10: 0.0
    property real psiCpuFull60: 0.0
    property real psiMemSome10: 0.0
    property real psiMemSome60: 0.0
    property real psiMemFull10: 0.0
    property real psiMemFull60: 0.0
    property real psiIoSome10: 0.0
    property real psiIoSome60: 0.0
    property real psiIoFull10: 0.0
    property real psiIoFull60: 0.0

    property int healthScore: 100
    property string pressureState: "optimal"
    property string bottleneckKind: "none"
    property string activePowerProfile: (theme && theme.powerProfile) ? theme.powerProfile : "balanced"
    property var rawSuggestions: []
    property var smartSuggestions: []
    property int urgentSuggestionsCount: 0
    property var appliedOptimizations: []
    property var _optQueue: []
    property bool optBusy: false

    ListModel {
        id: procModel
    }
    ListModel {
        id: openAppsModel
    }
    ListModel {
        id: suggModel
    }

    property bool listScrollHold: false
    property bool _pendingListSync: false
    property bool _restoringScroll: false

    Timer {
        id: scrollHoldTimer
        interval: 2200
        repeat: false
        onTriggered: {
            monitorWin.listScrollHold = false;
            monitorWin.flushPendingListSync();
        }
    }

    function syncListModelLength(modelObj, targetLen) {
        if (!modelObj) return;
        const want = Math.max(0, Number(targetLen || 0));
        while (modelObj.count < want) {
            modelObj.append({ slot: modelObj.count });
        }
        if (modelObj.count > want) {
            modelObj.remove(want, modelObj.count - want);
        }
    }

    function holdListsForNavigation() {
        if (_restoringScroll) return;
        listScrollHold = true;
        scrollHoldTimer.restart();
    }

    function clearScrollHold() {
        scrollHoldTimer.stop();
        listScrollHold = false;
        _pendingListSync = false;
    }

    function flushPendingListSync() {
        if (!_pendingListSync || listScrollHold) return;
        _pendingListSync = false;
        rebuildOpenAppsList();
        syncProcessModel();
    }

    function viewTabLabel(tabId) {
        if (tabId === "all") return "Panel General";
        if (tabId === "apps") return "Apps Abiertas (" + openAppsTotalCount + ")";
        if (tabId === "procs") return "Procesos (" + runningProcesses + "/" + totalProcesses + ")";
        if (tabId === "silicon") return "Silicio & E/S";
        if (tabId === "opt") return "Optimización" + (urgentSuggestionsCount > 0 ? (" (" + urgentSuggestionsCount + ")") : "");
        return tabId;
    }

    onPollMsChanged: restartStreamCleanly()
    onSortByChanged: restartStreamCleanly()
    onSearchQueryChanged: {
        clearScrollHold();
        syncProcessModel();
        rebuildOpenAppsList();
    }
    onUiSortKeyChanged: {
        clearScrollHold();
        syncProcessModel();
    }
    onUiSortDescChanged: {
        clearScrollHold();
        syncProcessModel();
    }

    Connections {
        target: monitorWin.theme
        ignoreUnknownSignals: true
        function onHyprToplevelsChanged() {
            if (monitorWin.listScrollHold) {
                monitorWin._pendingListSync = true;
            } else {
                monitorWin.rebuildOpenAppsList();
                monitorWin.syncProcessModel();
            }
        }
        function on_RawWindowStateSeqChanged() {
            if (monitorWin.listScrollHold) {
                monitorWin._pendingListSync = true;
            } else {
                monitorWin.rebuildOpenAppsList();
                monitorWin.syncProcessModel();
            }
        }
    }

    // =========================================================================
    // HELPERS JS PURO QT6 V4 (Compatible sin metodos ES2019+)
    // =========================================================================
    function pad2(n) {
        const s = String(Math.floor(Math.max(0, n)));
        return s.length < 2 ? ("0" + s) : s;
    }

    function formatUptime(secs) {
        const s = Math.max(0, Math.floor(Number(secs) || 0));
        const days = Math.floor(s / 86400);
        const hrs = Math.floor((s % 86400) / 3600);
        const mins = Math.floor((s % 3600) / 60);
        const remS = s % 60;
        if (days > 0) {
            return days + "d " + pad2(hrs) + ":" + pad2(mins) + ":" + pad2(remS);
        }
        return pad2(hrs) + ":" + pad2(mins) + ":" + pad2(remS);
    }

    function formatRateKibs(kibs) {
        const v = Math.max(0.0, Number(kibs) || 0.0);
        if (v >= 1024.0) {
            return (v / 1024.0).toFixed(2).replace(".", ",") + " MiB/s";
        }
        return v.toFixed(1).replace(".", ",") + " KiB/s";
    }

    function formatMibHuman(mib) {
        const v = Math.max(0.0, Number(mib) || 0.0);
        if (v >= 1024.0) {
            return (v / 1024.0).toFixed(2).replace(".", ",") + " GiB";
        }
        return v.toFixed(1).replace(".", ",") + " MiB";
    }

    function formatGib(gib) {
        const v = Math.max(0.0, Number(gib) || 0.0);
        return v.toFixed(1).replace(".", ",") + " GiB";
    }

    function formatTemp(val) {
        if (val === null || val === undefined || isNaN(Number(val))) return "--";
        return Number(val).toFixed(1).replace(".", ",") + " °C";
    }

    function formatWatts(val) {
        if (val === null || val === undefined || isNaN(Number(val))) return "--";
        return Number(val).toFixed(1).replace(".", ",") + " W";
    }

    function stateShortLabel(st) {
        const ch = String(st || "?").charAt(0).toUpperCase();
        if (ch === "R") return "R · Activo";
        if (ch === "S") return "S · Espera";
        if (ch === "I") return "I · Reposo";
        if (ch === "D") return "D · Disco";
        if (ch === "T") return "T · Pausa";
        if (ch === "Z") return "Z · Zombi";
        return ch;
    }

    function isDgpuSuspended() {
        const s = String(dgpuPowerState || "").toLowerCase();
        return s.indexOf("d3cold") !== -1 || s.indexOf("suspend") !== -1;
    }

    function closeMonitorWindow() {
        if (standaloneMode) {
            requestStandaloneQuit();
        } else if (theme && typeof theme.closeMonitorApp === "function") {
            theme.closeMonitorApp();
        }
    }

    function showToast(msg, isError) {
        toastText = String(msg || "");
        toastIsError = Boolean(isError);
        toastVisible = toastText.length > 0;
        if (toastVisible) {
            toastHideTimer.restart();
        }
    }

    function restartStreamCleanly() {
        streamErrorText = "";
        if (!monitorWin.visible || monitorWin.paused) return;
        _streamRestarting = true;
        streamRestartTimer.restart();
    }

    function applySortKey(colKey) {
        if (uiSortKey === colKey) {
            uiSortDesc = !uiSortDesc;
        } else {
            uiSortKey = colKey;
            uiSortDesc = (colKey === "cpu" || colKey === "rss" || colKey === "threads");
        }
        if (colKey === "cpu" || colKey === "rss" || colKey === "pid" || colKey === "name") {
            if (sortBy !== colKey) {
                sortBy = colKey;
            }
        }
    }

    function sendProcessSignal(pid, sig, procName) {
        if (pid <= 1) return;
        if (signalProc.running) {
            showToast("Hay otra señal en curso; espera un instante.", true);
            return;
        }
        signalProc.targetPid = pid;
        signalProc.targetSig = sig;
        signalProc.targetName = procName || ("PID " + pid);
        signalProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; exec nimbo monitor signal --pid \"$1\" --sig \"$2\"",
            "sh",
            String(pid),
            String(sig)
        ];
        signalProc.running = true;
    }

    function pressureLabel(stateStr) {
        if (stateStr === "critical") return "Contención Crítica";
        if (stateStr === "elevated") return "Carga Elevada";
        return "Óptimo";
    }

    function bottleneckLabel(kindStr) {
        if (kindStr === "memory") return "Memoria";
        if (kindStr === "io") return "Disco / E/S";
        if (kindStr === "cpu") return "CPU";
        if (kindStr === "thermal") return "Térmico";
        return "Sin cuello";
    }

    function powerProfileLabel(prof) {
        if (prof === "power-saver") return "Ahorro";
        if (prof === "performance") return "Rendimiento";
        if (prof === "balanced") return "Equilibrado";
        return "Sistema";
    }

    function healthToneColor(score, stateStr) {
        if (stateStr === "critical" || Number(score) < 60) return cDanger;
        if (stateStr === "elevated" || Number(score) < 85) return cAccent;
        return cText;
    }

    function suggestionActionLabel(actionStr) {
        if (actionStr === "eco") return "Modo Eco +10";
        if (actionStr === "restore") return "Reanudar y Restaurar";
        if (actionStr === "power-profile") return "Cambiar Perfil";
        if (actionStr === "term") return "Liberar (TERM)";
        return "Aplicar";
    }

    function findAppliedOpt(key) {
        const list = appliedOptimizations || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].key === key) return list[i];
        }
        return null;
    }

    function upsertAppliedOptimization(entry) {
        const list = appliedOptimizations || [];
        const next = [];
        let replaced = false;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].key === entry.key) {
                next.push(entry);
                replaced = true;
            } else {
                next.push(list[i]);
            }
        }
        if (!replaced) next.unshift(entry);
        appliedOptimizations = next;
        rebuildSmartSuggestions();
    }

    function removeAppliedOptimization(key) {
        const list = appliedOptimizations || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].key !== key) next.push(list[i]);
        }
        appliedOptimizations = next;
        rebuildSmartSuggestions();
    }

    function rebuildSmartSuggestions() {
        const raw = rawSuggestions || [];
        const pidMap = _pidWindowMap || ({});
        const keyMap = _keyWindowMap || ({});
        const out = [];
        let urgent = 0;

        for (let i = 0; i < raw.length; i++) {
            const s = raw[i];
            if (!s) continue;
            const pidNum = Number(s.pid || 0);
            const pName = String(s.proc_name || "");
            const actionStr = String(s.action || "");
            const targetVal = String(s.target_value || "");
            const isOpt = Boolean(s.optional);

            let tl = null;
            if (pidNum > 0) {
                tl = pidMap[pidNum] || keyMap[pName.toLowerCase()] || null;
            }
            // Nunca degradar ni terminar la ventana enfocada actualmente por el usuario
            if (tl && tl.isFocused) continue;
            if (tl && !tl.isFocused && actionStr === "term" && pressureState !== "critical") continue;

            // Omitir sugerencias cuyo ajuste ya esté aplicado en sesión o activo actualmente
            if (actionStr === "eco" && pidNum > 0 && findAppliedOpt("pid:" + pidNum) !== null) continue;
            if (actionStr === "power-profile" && activePowerProfile === targetVal) continue;

            let ctxTag = "Sistema · amd_pstate";
            if (pidNum > 0) {
                ctxTag = tl ? ("Ventana · " + tl.wsLabel) : "2º plano · Sin ventana";
            }

            if (!isOpt) urgent += 1;

            out.push({
                id: String(s.id || (actionStr + ":" + pidNum + ":" + i)),
                severity: String(s.severity || "info"),
                category: String(s.category || "cpu"),
                title: String(s.title || ""),
                detail: String(s.detail || ""),
                impact: String(s.impact || ""),
                action: actionStr,
                pid: pidNum,
                procName: pName,
                targetValue: targetVal,
                prevNice: Number(s.prev_nice || 0),
                optional: isOpt,
                contextTag: ctxTag,
                hasWindow: Boolean(tl),
                winAddress: tl ? String(tl.address || "") : "",
                winAppKey: tl ? String(tl.appKey || "") : "",
                actionLabel: suggestionActionLabel(actionStr)
            });
        }

        const prevSuggY = suggListView ? suggListView.contentY : 0;
        urgentSuggestionsCount = urgent;
        smartSuggestions = out;
        syncListModelLength(suggModel, out.length);
        if (suggListView && prevSuggY > 0 && suggListView.contentHeight > 0) {
            _restoringScroll = true;
            const maxSuggY = Math.max(0, suggListView.contentHeight - suggListView.height);
            suggListView.contentY = Math.max(0, Math.min(maxSuggY, prevSuggY));
            _restoringScroll = false;
        }
    }

    function drainOptQueue() {
        if (optProc.running) {
            optBusy = true;
            return;
        }
        const q = _optQueue || [];
        if (q.length === 0) {
            optBusy = false;
            return;
        }
        const task = q[0];
        _optQueue = q.slice(1);
        optBusy = true;
        optProc.currentTask = task;
        if (task.kind === "eco") {
            optProc.command = [
                "sh", "-c",
                "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; exec nimbo monitor optimize --action eco --pid \"$1\" --nice \"$2\"",
                "sh",
                String(task.pid),
                String(task.targetNice || 10)
            ];
        } else if (task.kind === "restore") {
            optProc.command = [
                "sh", "-c",
                "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; exec nimbo monitor optimize --action restore --pid \"$1\" --nice \"$2\"",
                "sh",
                String(task.pid),
                String(task.targetNice || 0)
            ];
        } else if (task.kind === "power-profile") {
            optProc.command = [
                "sh", "-c",
                "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; exec nimbo monitor optimize --action power-profile --value \"$1\"",
                "sh",
                String(task.profile)
            ];
        } else {
            optBusy = false;
            return;
        }
        optProc.running = true;
    }

    function enqueueOptTask(task) {
        const next = (_optQueue || []).slice();
        next.push(task);
        _optQueue = next;
        drainOptQueue();
    }

    function applyProcessEco(pid, procName, prevNice) {
        const cleanPid = Number(pid || 0);
        if (cleanPid <= 1) return;
        enqueueOptTask({
            kind: "eco",
            pid: cleanPid,
            procName: String(procName || ("PID " + cleanPid)),
            prevNice: Number(prevNice || 0),
            targetNice: 10
        });
    }

    function restoreProcessPriority(pid, procName, targetNice) {
        const cleanPid = Number(pid || 0);
        if (cleanPid <= 1) return;
        enqueueOptTask({
            kind: "restore",
            pid: cleanPid,
            procName: String(procName || ("PID " + cleanPid)),
            targetNice: (targetNice !== undefined && targetNice !== null) ? Number(targetNice) : 0
        });
    }

    function applyPowerProfileOpt(targetProf) {
        const cleanProf = String(targetProf || "").trim();
        if (cleanProf.length === 0) return;
        enqueueOptTask({
            kind: "power-profile",
            profile: cleanProf,
            isRevert: false,
            revertKey: ""
        });
    }

    function revertOptimizationByKey(key) {
        const entry = findAppliedOpt(key);
        if (!entry) return;
        if (entry.action === "eco") {
            restoreProcessPriority(entry.pid, entry.procName, entry.prevNice);
        } else if (entry.action === "power-profile" && entry.prevProfile) {
            enqueueOptTask({
                kind: "power-profile",
                profile: entry.prevProfile,
                isRevert: true,
                revertKey: entry.key
            });
        }
    }

    function revertAllOptimizations() {
        const list = (appliedOptimizations || []).slice();
        for (let i = 0; i < list.length; i++) {
            const entry = list[i];
            if (!entry) continue;
            revertOptimizationByKey(entry.key);
        }
    }

    function executeSuggestionItem(item) {
        if (!item) return;
        const act = String(item.action || "");
        if (act === "eco") {
            applyProcessEco(item.pid, item.procName, item.prevNice);
        } else if (act === "restore") {
            restoreProcessPriority(item.pid, item.procName, Number(item.targetValue || 0));
        } else if (act === "power-profile") {
            applyPowerProfileOpt(item.targetValue);
        } else if (act === "term") {
            sendProcessSignal(Number(item.pid), "TERM", String(item.procName || ""));
        }
    }

    function _dispatchHyprWindowByAddr(addr, luaAction) {
        const hexAddr = String(addr || "").trim().replace(/^0x/i, "").replace(/[^0-9a-fA-F]/g, "").toLowerCase();
        if (hexAddr.length === 0) return "";
        const normAddr = "0x" + hexAddr;
        Quickshell.execDetached([
            "hyprctl", "eval",
            "for _, w in ipairs(hl.get_windows() or {}) do " +
            "  if tostring(w.address or ''):lower() == '" + normAddr + "' then " +
            "    hl.dispatch(" + luaAction + ") " +
            "    break " +
            "  end " +
            "end"
        ]);
        return normAddr;
    }

    function focusWindowEntry(appKey, addr) {
        const cleanAddr = String(addr || "").trim();
        const cleanKey = String(appKey || "").trim();
        if (theme && typeof theme.focusHyprWindow === "function") {
            theme.focusHyprWindow(cleanKey, cleanAddr);
        } else {
            _dispatchHyprWindowByAddr(cleanAddr, "hl.dsp.focus({ window = w })");
        }
    }

    function closeWindowEntry(addr, appName) {
        const sentAddr = _dispatchHyprWindowByAddr(addr, "hl.dsp.window.close({ window = w })");
        if (sentAddr.length === 0) return;
        showToast("Solicitud de cierre enviada a " + (appName || sentAddr), false);
    }

    function stepSelectedProcess(delta) {
        const count = procModel.count;
        if (count <= 0) return;
        let curIdx = -1;
        for (let i = 0; i < count; i++) {
            const row = procModel.get(i);
            if (row && row.pid === selectedPid) {
                curIdx = i;
                break;
            }
        }
        let nextIdx = 0;
        if (curIdx >= 0) {
            nextIdx = Math.max(0, Math.min(count - 1, curIdx + delta));
        } else {
            nextIdx = delta > 0 ? 0 : (count - 1);
        }
        const target = procModel.get(nextIdx);
        if (target) {
            selectedPid = target.pid;
            killConfirmPid = -1;
            updateSelectedProcessMeta();
            procListView.positionViewAtIndex(nextIdx, ListView.Contain);
        }
    }

    function updateSelectedProcessMeta() {
        if (selectedPid <= 0) {
            selectedProcess = null;
            selectedProcessWindow = null;
            return;
        }
        const list = rawProcesses || [];
        let found = null;
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (p && Number(p.pid) === selectedPid) {
                found = p;
                break;
            }
        }
        selectedProcess = found;
        if (found) {
            const wByPid = _pidWindowMap[selectedPid] || null;
            const wByKey = _keyWindowMap[String(found.name || "").toLowerCase()] || null;
            selectedProcessWindow = wByPid || wByKey;
        } else {
            selectedProcessWindow = null;
        }
        if (killConfirmPid !== -1 && (!found || killConfirmPid !== selectedPid)) {
            killConfirmPid = -1;
        }
    }

    function rebuildOpenAppsList() {
        const hList = (theme && theme.hyprToplevels) ? theme.hyprToplevels : [];
        const procs = rawProcesses || [];
        const procByPid = ({});
        for (let i = 0; i < procs.length; i++) {
            const pr = procs[i];
            if (pr && pr.pid) procByPid[Number(pr.pid)] = pr;
        }

        const pidMap = ({});
        const keyMap = ({});
        const allWins = [];

        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!ht || (theme && typeof theme.isLiveHyprToplevel === "function" && !theme.isLiveHyprToplevel(ht))) continue;
            const ipc = ht.lastIpcObject || null;
            if (ipc && (ipc.mapped === false || ipc.hidden === true)) continue;

            const rawAddrVal = ht.address
                ? String(ht.address)
                : String((ipc && ipc.address) || "");
            const cleanAddr = rawAddrVal ? ("0x" + rawAddrVal.replace(/^0x/i, "")) : "";

            const wsObj = ht.workspace || (ipc && ipc.workspace) || null;
            const wsId = wsObj ? Number(wsObj.id || 0) : 0;
            const wsName = wsObj ? String(wsObj.name || "") : "";
            const isSpec = wsName.indexOf("special:") === 0;
            if (!isSpec && wsId <= 0) continue;
            let wsLabel = "WS";
            if (isSpec) {
                const slug = wsName.slice(8);
                wsLabel = "S · " + (slug === "special" ? "MAIN" : slug.toUpperCase());
            } else if (wsId > 0) {
                const dIdx = Math.floor((wsId - 1) / 10) + 1;
                const pIdx = ((wsId - 1) % 10) + 1;
                wsLabel = "E" + dIdx + " · P" + pIdx;
            }

            let aKey = "";
            if (theme && typeof theme.toplevelAppKey === "function") {
                aKey = String(theme.toplevelAppKey(ht) || "");
            } else if (ipc) {
                aKey = String(ipc["class"] || ipc.initialClass || ipc.initial_class || "");
            }
            let aName = aKey || "Ventana";
            if (theme && typeof theme.resolveAppIdToName === "function") {
                aName = theme.resolveAppIdToName(aKey) || aKey || "Ventana";
            }
            const iconSrc = (theme && typeof theme.resolveAppIdToIcon === "function")
                ? String(theme.resolveAppIdToIcon(aKey) || "")
                : "";
            const wTitle = String(ht.title || (ipc && ipc.title) || aName);
            const winPid = (ipc && ipc.pid) ? Number(ipc.pid) : 0;
            const isFloating = Boolean(ipc && ipc.floating);
            const isFocused = Boolean(ht.activated);

            const parts = aName.trim().split(/\s+/);
            const monogram = parts.length >= 2
                ? (parts[0].charAt(0) + parts[1].charAt(0)).toUpperCase()
                : aName.slice(0, 2).toUpperCase();

            let matchedProc = (winPid > 0 && procByPid[winPid]) ? procByPid[winPid] : null;
            if (!matchedProc && aKey.length >= 2) {
                const keyLow = aKey.toLowerCase();
                for (let k = 0; k < procs.length; k++) {
                    const pr = procs[k];
                    if (!pr) continue;
                    const pNameLow = String(pr.name || "").toLowerCase();
                    if (pNameLow === keyLow || (keyLow.length >= 3 && (pNameLow.indexOf(keyLow) !== -1 || keyLow.indexOf(pNameLow) !== -1))) {
                        matchedProc = pr;
                        break;
                    }
                }
            }

            const entry = {
                address: cleanAddr,
                wsId: wsId,
                wsName: wsName,
                wsLabel: wsLabel,
                isSpecial: isSpec,
                appKey: aKey,
                appName: aName,
                winTitle: wTitle,
                iconSource: iconSrc,
                monogram: monogram || "AP",
                winPid: winPid,
                matchedPid: matchedProc ? Number(matchedProc.pid) : winPid,
                hasProcMetrics: Boolean(matchedProc),
                cpuPct: matchedProc ? Number(matchedProc.cpu_pct || 0) : -1,
                rssMib: matchedProc ? Number(matchedProc.rss_mib || 0) : -1,
                isFloating: isFloating,
                isFocused: isFocused
            };

            if (winPid > 0 && !pidMap[winPid]) {
                pidMap[winPid] = entry;
            }
            if (aKey.length > 0) {
                const kl = aKey.toLowerCase();
                if (!keyMap[kl]) keyMap[kl] = entry;
            }
            allWins.push(entry);
        }

        _pidWindowMap = pidMap;
        _keyWindowMap = keyMap;
        openAppsTotalCount = allWins.length;

        const q = String(searchQuery || "").trim().toLowerCase();
        const filtered = [];
        for (let j = 0; j < allWins.length; j++) {
            const w = allWins[j];
            if (q.length > 0) {
                const hay = (w.appName + " " + w.appKey + " " + w.winTitle + " " + w.wsLabel + " " + w.matchedPid).toLowerCase();
                if (hay.indexOf(q) === -1) continue;
            }
            filtered.push(w);
        }

        filtered.sort(function(a, b) {
            if (a.isFocused !== b.isFocused) return a.isFocused ? -1 : 1;
            if (a.isSpecial !== b.isSpecial) return a.isSpecial ? 1 : -1;
            if (a.wsId !== b.wsId) return a.wsId - b.wsId;
            return a.appName.localeCompare(b.appName);
        });

        const prevAppsY = openAppsView ? openAppsView.contentY : 0;
        openAppsList = filtered;
        syncListModelLength(openAppsModel, filtered.length);
        if (openAppsView && prevAppsY > 0 && openAppsView.contentHeight > 0) {
            _restoringScroll = true;
            const maxAppsY = Math.max(0, openAppsView.contentHeight - openAppsView.height);
            openAppsView.contentY = Math.max(0, Math.min(maxAppsY, prevAppsY));
            _restoringScroll = false;
        }
        updateSelectedProcessMeta();
        rebuildSmartSuggestions();
    }

    function syncProcessModel() {
        const src = rawProcesses || [];
        const q = String(searchQuery || "").trim().toLowerCase();
        const filtered = [];
        let maxCpu = 10.0;
        let maxRss = Math.max(64.0, memTotalMib > 0 ? memTotalMib * 0.25 : 512.0);

        for (let i = 0; i < src.length; i++) {
            const p = src[i];
            if (!p) continue;
            const pidNum = Number(p.pid || 0);
            const pName = String(p.name || "");
            const pCmd = String(p.cmdline || "");
            const pState = String(p.state || "?");
            if (q.length > 0) {
                const hay = (pidNum + " " + pName + " " + pCmd + " " + pState).toLowerCase();
                if (hay.indexOf(q) === -1) continue;
            }
            const cpuVal = Number(p.cpu_pct || 0.0);
            const rssVal = Number(p.rss_mib || 0.0);
            if (cpuVal > maxCpu) maxCpu = cpuVal;
            if (rssVal > maxRss) maxRss = rssVal;
            filtered.push(p);
        }

        const key = uiSortKey;
        const desc = uiSortDesc;
        filtered.sort(function(a, b) {
            let cmp = 0;
            if (key === "cpu") {
                cmp = Number(a.cpu_pct || 0) - Number(b.cpu_pct || 0);
                if (Math.abs(cmp) < 0.001) cmp = Number(a.rss_mib || 0) - Number(b.rss_mib || 0);
            } else if (key === "rss") {
                cmp = Number(a.rss_mib || 0) - Number(b.rss_mib || 0);
                if (Math.abs(cmp) < 0.001) cmp = Number(a.cpu_pct || 0) - Number(b.cpu_pct || 0);
            } else if (key === "pid") {
                cmp = Number(a.pid || 0) - Number(b.pid || 0);
            } else if (key === "threads") {
                cmp = Number(a.threads || 0) - Number(b.threads || 0);
            } else if (key === "state") {
                cmp = String(a.state || "").localeCompare(String(b.state || ""));
            } else {
                cmp = String(a.name || "").toLowerCase().localeCompare(String(b.name || "").toLowerCase());
            }
            if (cmp === 0) {
                cmp = Number(a.pid || 0) - Number(b.pid || 0);
                return desc ? -cmp : cmp;
            }
            return desc ? -cmp : cmp;
        });

        const pidMap = _pidWindowMap || ({});
        const keyMap = _keyWindowMap || ({});
        const rows = [];
        const cpuDenom = Math.max(15.0, maxCpu);
        const rssDenom = Math.max(64.0, maxRss);

        for (let i = 0; i < filtered.length; i++) {
            const p = filtered[i];
            const pidNum = Number(p.pid || 0);
            const pName = String(p.name || "proceso");
            const tl = pidMap[pidNum] || keyMap[pName.toLowerCase()] || null;
            const cpuVal = Number(p.cpu_pct || 0.0);
            const rssVal = Number(p.rss_mib || 0.0);
            const ratio = (key === "rss")
                ? Math.max(0.02, Math.min(1.0, rssVal / rssDenom))
                : Math.max(0.02, Math.min(1.0, cpuVal / cpuDenom));

            rows.push({
                pid: pidNum,
                name: pName,
                cmdline: String(p.cmdline || pName),
                stateCode: String(p.state || "?"),
                niceVal: Number(p.nice || 0),
                threads: Number(p.threads || 1),
                cpuPct: cpuVal,
                rssMib: rssVal,
                vmRssMib: Number(p.vm_rss_mib || rssVal),
                mine: Boolean(p.mine),
                isProtected: Boolean(p["protected"]),
                hasWindow: Boolean(tl),
                winAddress: tl ? String(tl.address || "") : "",
                winAppKey: tl ? String(tl.appKey || "") : "",
                barRatio: ratio
            });
        }

        const prevProcY = procListView ? procListView.contentY : 0;
        const common = Math.min(procModel.count, rows.length);
        for (let i = 0; i < common; i++) {
            procModel.set(i, rows[i]);
        }
        if (rows.length > procModel.count) {
            for (let i = procModel.count; i < rows.length; i++) {
                procModel.append(rows[i]);
            }
        } else if (procModel.count > rows.length) {
            procModel.remove(rows.length, procModel.count - rows.length);
        }
        if (procListView && prevProcY > 0 && procListView.contentHeight > 0) {
            _restoringScroll = true;
            const maxProcY = Math.max(0, procListView.contentHeight - procListView.height);
            procListView.contentY = Math.max(0, Math.min(maxProcY, prevProcY));
            _restoringScroll = false;
        }
        updateSelectedProcessMeta();
    }

    function applyTelemetryFrame(obj) {
        if (!obj || typeof obj !== "object") return;
        frameCount += 1;
        streamErrorText = "";

        if (obj.hostname) hostStr = String(obj.hostname);
        else if (theme && theme.userHost) hostStr = theme.userHost;
        if (obj.kernel) kernelStr = String(obj.kernel);
        else if (theme && theme.kernelVersion) kernelStr = theme.kernelVersion;

        if (obj.cpu_model) cpuModel = String(obj.cpu_model);
        if (obj.cpu_threads !== undefined) cpuThreads = Number(obj.cpu_threads) || 0;
        if (obj.cpu_usage_pct !== undefined) {
            const cPct = Math.max(0.0, Math.min(100.0, Number(obj.cpu_usage_pct) || 0.0));
            cpuUsagePct = cPct;
            const nextCpu = cpuHistory.slice(1);
            nextCpu.push(cPct);
            cpuHistory = nextCpu;
        }
        if (obj.cpu_freq_mhz !== undefined) cpuFreqMhz = Number(obj.cpu_freq_mhz) || 0.0;
        if (Array.isArray(obj.load_avg)) loadAvg = obj.load_avg;
        if (obj.uptime_secs !== undefined) uptimeSecs = Number(obj.uptime_secs) || 0.0;
        if (Array.isArray(obj.per_core_pct)) perCorePct = obj.per_core_pct;
        cpuTempC = (obj.cpu_temp_c !== undefined) ? obj.cpu_temp_c : null;
        packagePowerWatts = (obj.package_power_watts !== undefined) ? obj.package_power_watts : null;
        if (Array.isArray(obj.fans)) fansList = obj.fans;

        if (obj.mem_total_mib !== undefined) memTotalMib = Number(obj.mem_total_mib) || 0.0;
        if (obj.mem_used_mib !== undefined) memUsedMib = Number(obj.mem_used_mib) || 0.0;
        if (obj.mem_avail_mib !== undefined) memAvailMib = Number(obj.mem_avail_mib) || 0.0;
        if (obj.mem_cached_mib !== undefined) memCachedMib = Number(obj.mem_cached_mib) || 0.0;
        if (obj.mem_pct !== undefined) memPct = Math.max(0.0, Math.min(100.0, Number(obj.mem_pct) || 0.0));
        if (obj.swap_total_mib !== undefined) swapTotalMib = Number(obj.swap_total_mib) || 0.0;
        if (obj.swap_used_mib !== undefined) swapUsedMib = Number(obj.swap_used_mib) || 0.0;
        if (obj.swap_pct !== undefined) swapPct = Math.max(0.0, Math.min(100.0, Number(obj.swap_pct) || 0.0));

        if (obj.igpu_model) igpuModel = String(obj.igpu_model);
        if (obj.gpu_usage_pct !== undefined) gpuUsagePct = Math.max(0.0, Math.min(100.0, Number(obj.gpu_usage_pct) || 0.0));
        gpuTempC = (obj.gpu_temp_c !== undefined) ? obj.gpu_temp_c : null;

        if (obj.dgpu_present !== undefined) dgpuPresent = Boolean(obj.dgpu_present);
        if (obj.dgpu_name !== undefined) dgpuName = String(obj.dgpu_name || "");
        if (obj.dgpu_power_state !== undefined) dgpuPowerState = String(obj.dgpu_power_state || "unknown");
        if (obj.dgpu_usage_pct !== undefined) dgpuUsagePct = Math.max(0.0, Math.min(100.0, Number(obj.dgpu_usage_pct) || 0.0));
        dgpuTempC = (obj.dgpu_temp_c !== undefined) ? obj.dgpu_temp_c : null;
        if (obj.dgpu_vram_used_mib !== undefined) dgpuVramUsedMib = Number(obj.dgpu_vram_used_mib) || 0.0;
        dgpuVramTotalMib = (obj.dgpu_vram_total_mib !== undefined) ? obj.dgpu_vram_total_mib : null;
        dgpuPowerWatts = (obj.dgpu_power_watts !== undefined) ? obj.dgpu_power_watts : null;

        if (obj.disk_read_kibs !== undefined) diskReadKibs = Math.max(0.0, Number(obj.disk_read_kibs) || 0.0);
        if (obj.disk_write_kibs !== undefined) diskWriteKibs = Math.max(0.0, Number(obj.disk_write_kibs) || 0.0);
        nvmeTempC = (obj.nvme_temp_c !== undefined) ? obj.nvme_temp_c : null;
        if (Array.isArray(obj.disks)) disksList = obj.disks;

        if (obj.net_rx_kibs !== undefined) {
            const rxVal = Math.max(0.0, Number(obj.net_rx_kibs) || 0.0);
            netRxKibs = rxVal;
            const nextRx = rxHistory.slice(1);
            nextRx.push(rxVal);
            rxHistory = nextRx;
        }
        if (obj.net_tx_kibs !== undefined) {
            const txVal = Math.max(0.0, Number(obj.net_tx_kibs) || 0.0);
            netTxKibs = txVal;
            const nextTx = txHistory.slice(1);
            nextTx.push(txVal);
            txHistory = nextTx;
        }
        if (obj.net_rx_total_mib !== undefined) netRxTotalMib = Math.max(0.0, Number(obj.net_rx_total_mib) || 0.0);
        if (obj.net_tx_total_mib !== undefined) netTxTotalMib = Math.max(0.0, Number(obj.net_tx_total_mib) || 0.0);
        if (obj.active_iface !== undefined) activeIface = String(obj.active_iface || "");

        if (obj.total_processes !== undefined) totalProcesses = Number(obj.total_processes) || 0;
        if (obj.running_processes !== undefined) runningProcesses = Number(obj.running_processes) || 0;
        if (Array.isArray(obj.processes)) {
            rawProcesses = obj.processes;
        }

        if (obj.psi && typeof obj.psi === "object") {
            psiSupported = Boolean(obj.psi.supported);
            if (obj.psi.cpu) {
                psiCpuSome10 = Math.max(0.0, Number(obj.psi.cpu.some_avg10) || 0.0);
                psiCpuSome60 = Math.max(0.0, Number(obj.psi.cpu.some_avg60) || 0.0);
                psiCpuFull10 = Math.max(0.0, Number(obj.psi.cpu.full_avg10) || 0.0);
                psiCpuFull60 = Math.max(0.0, Number(obj.psi.cpu.full_avg60) || 0.0);
            }
            if (obj.psi.memory) {
                psiMemSome10 = Math.max(0.0, Number(obj.psi.memory.some_avg10) || 0.0);
                psiMemSome60 = Math.max(0.0, Number(obj.psi.memory.some_avg60) || 0.0);
                psiMemFull10 = Math.max(0.0, Number(obj.psi.memory.full_avg10) || 0.0);
                psiMemFull60 = Math.max(0.0, Number(obj.psi.memory.full_avg60) || 0.0);
            }
            if (obj.psi.io) {
                psiIoSome10 = Math.max(0.0, Number(obj.psi.io.some_avg10) || 0.0);
                psiIoSome60 = Math.max(0.0, Number(obj.psi.io.some_avg60) || 0.0);
                psiIoFull10 = Math.max(0.0, Number(obj.psi.io.full_avg10) || 0.0);
                psiIoFull60 = Math.max(0.0, Number(obj.psi.io.full_avg60) || 0.0);
            }
        }
        if (obj.health_score !== undefined) healthScore = Math.max(0, Math.min(100, Math.round(Number(obj.health_score) || 100)));
        if (obj.pressure_state) pressureState = String(obj.pressure_state);
        if (obj.bottleneck) bottleneckKind = String(obj.bottleneck);
        if (obj.power_profile && String(obj.power_profile) !== "unknown") {
            activePowerProfile = String(obj.power_profile);
        } else if (theme && theme.powerProfile) {
            activePowerProfile = String(theme.powerProfile);
        }
        if (Array.isArray(obj.suggestions)) {
            rawSuggestions = obj.suggestions;
        }

        if (monitorWin.listScrollHold) {
            monitorWin._pendingListSync = true;
        } else {
            rebuildOpenAppsList();
            syncProcessModel();
        }
        cpuHistoryCanvas.requestPaint();
        netHistoryCanvas.requestPaint();
    }

    // =========================================================================
    // PROCESOS Y TEMPORIZADORES (0% CPU en reposo cuando la ventana está cerrada)
    // =========================================================================
    Timer {
        id: streamRestartTimer
        interval: 30
        repeat: false
        onTriggered: monitorWin._streamRestarting = false
    }

    Timer {
        id: toastHideTimer
        interval: 3800
        repeat: false
        onTriggered: monitorWin.toastVisible = false
    }

    Timer {
        id: killConfirmTimer
        interval: 4000
        repeat: false
        onTriggered: monitorWin.killConfirmPid = -1
    }

    Process {
        id: streamProc
        property string rawErr: ""
        running: monitorWin.visible && !monitorWin.paused && !monitorWin._streamRestarting
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; exec nimbo monitor stream --interval-ms " + monitorWin.pollMs + " --limit 90 --sort " + monitorWin.sortBy
        ]
        onStarted: rawErr = ""
        stdout: SplitParser {
            onRead: line => {
                const clean = String(line || "").trim();
                if (clean.length === 0) return;
                try {
                    const obj = JSON.parse(clean);
                    monitorWin.applyTelemetryFrame(obj);
                } catch (e) {}
            }
        }
        stderr: SplitParser {
            splitMarker: ""
            onRead: chunk => {
                streamProc.rawErr += chunk;
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (monitorWin.visible && !monitorWin.paused && !monitorWin._streamRestarting && exitCode !== 0) {
                const errClean = (streamProc.rawErr || "").trim();
                monitorWin.streamErrorText = errClean.length > 0
                    ? errClean
                    : ("nimbo monitor stream finalizó con código " + exitCode);
            }
        }
    }

    Process {
        id: signalProc
        property string rawOut: ""
        property string rawErr: ""
        property int targetPid: 0
        property string targetSig: ""
        property string targetName: ""
        running: false
        onStarted: {
            rawOut = "";
            rawErr = "";
        }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { signalProc.rawOut += chunk; }
        }
        stderr: SplitParser {
            splitMarker: ""
            onRead: chunk => { signalProc.rawErr += chunk; }
        }
        onExited: (exitCode, exitStatus) => {
            const raw = (signalProc.rawOut || "").trim();
            const err = (signalProc.rawErr || "").trim();
            let parsed = null;
            if (raw.length > 0) {
                try { parsed = JSON.parse(raw); } catch (e) {}
            }
            if (parsed && parsed.ok === true) {
                monitorWin.showToast(
                    "Señal " + (parsed.signal || signalProc.targetSig) + " enviada a " + signalProc.targetName + " (PID " + (parsed.pid || signalProc.targetPid) + ")",
                    false
                );
            } else if (parsed && parsed.error) {
                monitorWin.showToast(String(parsed.error), true);
            } else if (exitCode === 0) {
                monitorWin.showToast("Señal " + signalProc.targetSig + " enviada a PID " + signalProc.targetPid, false);
            } else {
                monitorWin.showToast(err.length > 0 ? err : ("Fallo al enviar señal " + signalProc.targetSig + " (código " + exitCode + ")"), true);
            }
        }
    }

    Process {
        id: optProc
        property string rawOut: ""
        property string rawErr: ""
        property var currentTask: null
        running: false
        onStarted: {
            rawOut = "";
            rawErr = "";
        }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { optProc.rawOut += chunk; }
        }
        stderr: SplitParser {
            splitMarker: ""
            onRead: chunk => { optProc.rawErr += chunk; }
        }
        onExited: (exitCode, exitStatus) => {
            const raw = (optProc.rawOut || "").trim();
            const err = (optProc.rawErr || "").trim();
            const task = optProc.currentTask;
            optProc.currentTask = null;

            let parsed = null;
            if (raw.length > 0) {
                try { parsed = JSON.parse(raw); } catch (e) {}
            }

            if (parsed && parsed.ok === true && task) {
                if (task.kind === "eco") {
                    const pName = String(parsed.proc_name || task.procName || ("PID " + task.pid));
                    const pPrevNice = (parsed.prev_nice !== undefined) ? Number(parsed.prev_nice) : Number(task.prevNice || 0);
                    const nNice = Number(parsed.new_nice || task.targetNice || 10);
                    const existing = monitorWin.findAppliedOpt("pid:" + task.pid);
                    const origNice = existing ? Number(existing.prevNice) : pPrevNice;
                    monitorWin.upsertAppliedOptimization({
                        key: "pid:" + task.pid,
                        action: "eco",
                        pid: task.pid,
                        procName: pName,
                        prevNice: origNice,
                        prevProfile: "",
                        label: pName + " (PID " + task.pid + ") → Eco nice +" + nNice
                    });
                    monitorWin.showToast("Modo Eco aplicado a " + pName + " (nice +" + nNice + ", ionice idle)", false);
                } else if (task.kind === "restore") {
                    const pName = String(parsed.proc_name || task.procName || ("PID " + task.pid));
                    monitorWin.removeAppliedOptimization("pid:" + task.pid);
                    const extra = parsed.resumed ? " y reanudado (CONT)" : "";
                    monitorWin.showToast("Prioridad restaurada en " + pName + " (nice " + Number(parsed.new_nice || 0) + ")" + extra, false);
                } else if (task.kind === "power-profile") {
                    const nextProf = String(parsed.profile || task.profile || "");
                    const prevProf = String(parsed.prev_profile || "");
                    monitorWin.activePowerProfile = nextProf;
                    if (monitorWin.theme && typeof monitorWin.theme.setPowerProfile === "function" && monitorWin.theme.powerProfile !== nextProf) {
                        monitorWin.theme.setPowerProfile(nextProf);
                    }
                    if (task.isRevert && task.revertKey) {
                        monitorWin.removeAppliedOptimization(task.revertKey);
                        monitorWin.showToast("Perfil de silicio restaurado a " + monitorWin.powerProfileLabel(nextProf), false);
                    } else {
                        const existingProf = monitorWin.findAppliedOpt("power-profile");
                        const origProf = (existingProf && existingProf.prevProfile) ? existingProf.prevProfile : prevProf;
                        if (origProf && origProf !== "unknown" && origProf !== nextProf) {
                            monitorWin.upsertAppliedOptimization({
                                key: "power-profile",
                                action: "power-profile",
                                pid: 0,
                                procName: "amd_pstate",
                                prevNice: 0,
                                prevProfile: origProf,
                                label: "Silicio: " + monitorWin.powerProfileLabel(origProf) + " → " + monitorWin.powerProfileLabel(nextProf)
                            });
                        } else if (origProf && origProf === nextProf) {
                            monitorWin.removeAppliedOptimization("power-profile");
                        }
                        monitorWin.showToast("Perfil de silicio cambiado a " + monitorWin.powerProfileLabel(nextProf), false);
                    }
                }
            } else if (parsed && parsed.error) {
                monitorWin.showToast(String(parsed.error), true);
            } else if (exitCode !== 0) {
                monitorWin.showToast(err.length > 0 ? err : ("Fallo en optimización (código " + exitCode + ")"), true);
            }

            Qt.callLater(monitorWin.drainOptQueue);
        }
    }

    // =========================================================================
    // SUPERFICIE PRINCIPAL Y ATAJOS DE TECLADO
    // =========================================================================
    FocusScope {
        id: rootScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (searchInput.activeFocus) {
                if (event.key === Qt.Key_Escape) {
                    if (monitorWin.searchQuery.length > 0) {
                        monitorWin.searchQuery = "";
                    }
                    rootScope.forceActiveFocus();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    rootScope.forceActiveFocus();
                    event.accepted = true;
                }
                return;
            }

            if (event.key === Qt.Key_Slash) {
                searchInput.forceActiveFocus();
                event.accepted = true;
            } else if (event.key === Qt.Key_C) {
                monitorWin.applySortKey("cpu");
                event.accepted = true;
            } else if (event.key === Qt.Key_M) {
                monitorWin.applySortKey("rss");
                event.accepted = true;
            } else if (event.key === Qt.Key_P) {
                monitorWin.applySortKey("pid");
                event.accepted = true;
            } else if (event.key === Qt.Key_N) {
                monitorWin.applySortKey("name");
                event.accepted = true;
            } else if (event.key === Qt.Key_Space) {
                monitorWin.paused = !monitorWin.paused;
                event.accepted = true;
            } else if (event.key === Qt.Key_1) {
                monitorWin.viewMode = "all";
                event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                monitorWin.viewMode = "apps";
                event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                monitorWin.viewMode = "procs";
                event.accepted = true;
            } else if (event.key === Qt.Key_4) {
                monitorWin.viewMode = "silicon";
                event.accepted = true;
            } else if (event.key === Qt.Key_5) {
                monitorWin.viewMode = "opt";
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                monitorWin.stepSelectedProcess(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Down) {
                monitorWin.stepSelectedProcess(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Q) {
                monitorWin.closeMonitorWindow();
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                if (monitorWin.killConfirmPid !== -1) {
                    monitorWin.killConfirmPid = -1;
                } else if (monitorWin.searchQuery.length > 0) {
                    monitorWin.searchQuery = "";
                } else {
                    monitorWin.closeMonitorWindow();
                }
                event.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: monitorWin.cBase
        }

        ColumnLayout {
            id: mainLayout
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // -----------------------------------------------------------------
            // 1. CABECERA PRINCIPAL (Identidad, Telemetría Host, Refresco, Vistas, Buscador)
            // -----------------------------------------------------------------
            Rectangle {
                id: headerCard
                Layout.fillWidth: true
                Layout.preferredHeight: headerInnerCol.implicitHeight + 16
                radius: monitorWin.cardRadius
                color: monitorWin.cBar
                border.width: 1
                border.color: monitorWin.cBorder

                ColumnLayout {
                    id: headerInnerCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    // Fila 1: Título + Metadatos de host + Tasa de refresco + Cerrar
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Row {
                            spacing: 8
                            Layout.alignment: Qt.AlignVCenter

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: monitorWin.paused ? monitorWin.cTextMuted : monitorWin.cAccent
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            NimboIcon {
                                name: "activity"
                                iconSize: 16
                                iconColor: monitorWin.cAccent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "NIMBO MONITOR"
                                color: monitorWin.cText
                                font.family: monitorWin.fBrand
                                font.pixelSize: 14
                                font.weight: Font.Black
                                font.letterSpacing: 0.9
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Host · Kernel · Uptime · LoadAvg
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            color: monitorWin.cTextSec
                            font.family: monitorWin.fMono
                            font.pixelSize: 10
                            text: {
                                const loadStr = (monitorWin.loadAvg && monitorWin.loadAvg.length >= 3)
                                    ? (Number(monitorWin.loadAvg[0] || 0).toFixed(2) + " " + Number(monitorWin.loadAvg[1] || 0).toFixed(2) + " " + Number(monitorWin.loadAvg[2] || 0).toFixed(2))
                                    : "0.00 0.00 0.00";
                                return monitorWin.hostStr +
                                    (monitorWin.kernelStr.length > 0 ? (" · " + monitorWin.kernelStr) : "") +
                                    " · up " + monitorWin.formatUptime(monitorWin.uptimeSecs) +
                                    " · load " + loadStr;
                            }
                        }

                        // Selector de tasa de refresco + Pausa
                        Row {
                            spacing: 4
                            Layout.alignment: Qt.AlignVCenter

                            Repeater {
                                model: [
                                    { label: "1,0s", ms: 1000 },
                                    { label: "1,5s", ms: 1500 },
                                    { label: "3,0s", ms: 3000 }
                                ]
                                delegate: Rectangle {
                                    id: ratePill
                                    required property var modelData
                                    readonly property bool active: !monitorWin.paused && monitorWin.pollMs === modelData.ms
                                    width: rateText.implicitWidth + 14
                                    height: 26
                                    radius: 8
                                    color: active ? monitorWin.cAccentSoft : (rateMouse.containsMouse ? monitorWin.cElevated : monitorWin.cMuted)
                                    border.width: 1
                                    border.color: active ? monitorWin.cAccent : monitorWin.cBorder

                                    Text {
                                        id: rateText
                                        anchors.centerIn: parent
                                        text: ratePill.modelData.label
                                        color: ratePill.active ? monitorWin.cAccent : monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 10
                                        font.weight: ratePill.active ? Font.Bold : Font.Medium
                                    }

                                    MouseArea {
                                        id: rateMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            monitorWin.paused = false;
                                            monitorWin.pollMs = ratePill.modelData.ms;
                                        }
                                    }
                                }
                            }

                            // Botón Pausa / Reanudar
                            Rectangle {
                                width: pauseRow.implicitWidth + 14
                                height: 26
                                radius: 8
                                color: monitorWin.paused ? monitorWin.cAccent : (pauseMouse.containsMouse ? monitorWin.cElevated : monitorWin.cMuted)
                                border.width: 1
                                border.color: monitorWin.paused ? monitorWin.cAccent : monitorWin.cBorder

                                Row {
                                    id: pauseRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    NimboIcon {
                                        name: monitorWin.paused ? "play" : "pause"
                                        iconSize: 11
                                        iconColor: monitorWin.paused ? monitorWin.cPureWhite : monitorWin.cTextSec
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: monitorWin.paused ? "Reanudar" : "Pausa"
                                        color: monitorWin.paused ? monitorWin.cPureWhite : monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: pauseMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: monitorWin.paused = !monitorWin.paused
                                }
                            }

                            // Botón Cerrar Ventana
                            Rectangle {
                                width: 26
                                height: 26
                                radius: 8
                                color: closeWinMouse.containsMouse ? monitorWin.cAccentSoft : monitorWin.cMuted
                                border.width: 1
                                border.color: closeWinMouse.containsMouse ? monitorWin.cAccent : monitorWin.cBorder

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    iconSize: 13
                                    iconColor: closeWinMouse.containsMouse ? monitorWin.cAccent : monitorWin.cTextSec
                                }

                                MouseArea {
                                    id: closeWinMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: monitorWin.closeMonitorWindow()
                                }
                            }
                        }
                    }

                    // Fila 2: Pestañas de vista (1..5) + Buscador (/)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Row {
                            spacing: 6
                            Layout.alignment: Qt.AlignVCenter

                            Repeater {
                                model: [
                                    { id: "all", keyHint: "1" },
                                    { id: "apps", keyHint: "2" },
                                    { id: "procs", keyHint: "3" },
                                    { id: "silicon", keyHint: "4" },
                                    { id: "opt", keyHint: "5" }
                                ]
                                delegate: Rectangle {
                                    id: viewTabPill
                                    required property var modelData
                                    readonly property bool active: monitorWin.viewMode === modelData.id
                                    width: viewTabRow.implicitWidth + 16
                                    height: 28
                                    radius: 9
                                    color: active ? monitorWin.cAccent : (viewTabMouse.containsMouse ? monitorWin.cElevated : monitorWin.cCard)
                                    border.width: 1
                                    border.color: active ? monitorWin.cAccent : monitorWin.cBorder

                                    Row {
                                        id: viewTabRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Rectangle {
                                            width: 15
                                            height: 15
                                            radius: 4
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: viewTabPill.active
                                                ? Qt.rgba(monitorWin.cPureWhite.r, monitorWin.cPureWhite.g, monitorWin.cPureWhite.b, 0.22)
                                                : monitorWin.cMuted

                                            Text {
                                                anchors.centerIn: parent
                                                text: viewTabPill.modelData.keyHint
                                                color: viewTabPill.active ? monitorWin.cPureWhite : monitorWin.cTextMuted
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                            }
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: monitorWin.viewTabLabel(viewTabPill.modelData.id)
                                            color: viewTabPill.active ? monitorWin.cPureWhite : monitorWin.cText
                                            font.family: monitorWin.fUI
                                            font.pixelSize: 11
                                            font.weight: viewTabPill.active ? Font.Bold : Font.Medium
                                        }
                                    }

                                    MouseArea {
                                        id: viewTabMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: monitorWin.viewMode = viewTabPill.modelData.id
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Indicador discreto de scroll congelado al navegar (clic para reanudar al instante)
                        Rectangle {
                            visible: monitorWin.listScrollHold
                            Layout.preferredWidth: scrollHoldPillRow.implicitWidth + 14
                            Layout.preferredHeight: 24
                            radius: 8
                            color: monitorWin.cAccentSoft
                            border.width: 1
                            border.color: monitorWin.cAccent

                            Row {
                                id: scrollHoldPillRow
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: "pause"
                                    iconSize: 10
                                    iconColor: monitorWin.cAccent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Scroll fijo"
                                    color: monitorWin.cAccent
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    monitorWin.clearScrollHold();
                                    monitorWin.rebuildOpenAppsList();
                                    monitorWin.syncProcessModel();
                                }
                            }
                        }

                        // Campo de búsqueda (/)
                        Rectangle {
                            Layout.preferredWidth: Math.max(170, Math.min(280, rootScope.width * 0.23))
                            Layout.preferredHeight: 28
                            radius: 9
                            color: monitorWin.cMuted
                            border.width: 1
                            border.color: searchInput.activeFocus ? monitorWin.cAccent : monitorWin.cBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9
                                anchors.rightMargin: 7
                                spacing: 6

                                NimboIcon {
                                    name: "search"
                                    iconSize: 12
                                    iconColor: searchInput.activeFocus ? monitorWin.cAccent : monitorWin.cTextSec
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    TextInput {
                                        id: searchInput
                                        anchors.fill: parent
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: monitorWin.cText
                                        selectionColor: monitorWin.cAccentSoft
                                        selectedTextColor: monitorWin.cText
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 11
                                        clip: true
                                        text: monitorWin.searchQuery
                                        onTextChanged: {
                                            if (monitorWin.searchQuery !== text) {
                                                monitorWin.searchQuery = text;
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Buscar app, proceso, PID... (/)"
                                        color: monitorWin.cTextMuted
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 10
                                        visible: searchInput.text.length === 0 && !searchInput.activeFocus
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    visible: monitorWin.searchQuery.length > 0
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    radius: 8
                                    color: clearSearchMouse.containsMouse ? monitorWin.cAccentSoft : monitorWin.cElevated

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        iconSize: 9
                                        iconColor: clearSearchMouse.containsMouse ? monitorWin.cAccent : monitorWin.cTextSec
                                    }

                                    MouseArea {
                                        id: clearSearchMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            monitorWin.searchQuery = "";
                                            searchInput.text = "";
                                            rootScope.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // 2. TOAST DE SEÑAL / ESTADO DE STREAMING EN CABECERA
            // -----------------------------------------------------------------
            Rectangle {
                visible: monitorWin.toastVisible || monitorWin.streamErrorText.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 9
                color: (monitorWin.streamErrorText.length > 0 || monitorWin.toastIsError)
                    ? Qt.rgba(monitorWin.cDanger.r, monitorWin.cDanger.g, monitorWin.cDanger.b, 0.16)
                    : monitorWin.cAccentSoft
                border.width: 1
                border.color: (monitorWin.streamErrorText.length > 0 || monitorWin.toastIsError)
                    ? monitorWin.cDanger
                    : monitorWin.cAccent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 8

                    NimboIcon {
                        name: (monitorWin.streamErrorText.length > 0 || monitorWin.toastIsError) ? "info" : "shield-check"
                        iconSize: 13
                        iconColor: (monitorWin.streamErrorText.length > 0 || monitorWin.toastIsError) ? monitorWin.cDanger : monitorWin.cAccent
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: monitorWin.streamErrorText.length > 0
                            ? ("Flujo detenido: " + monitorWin.streamErrorText)
                            : monitorWin.toastText
                        color: monitorWin.cText
                        font.family: monitorWin.fMono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }

                    Rectangle {
                        visible: monitorWin.streamErrorText.length > 0
                        Layout.preferredWidth: retryText.implicitWidth + 14
                        Layout.preferredHeight: 20
                        radius: 6
                        color: monitorWin.cAccent

                        Text {
                            id: retryText
                            anchors.centerIn: parent
                            text: "Reintentar"
                            color: monitorWin.cPureWhite
                            font.family: monitorWin.fMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: monitorWin.restartStreamCleanly()
                        }
                    }

                    Rectangle {
                        visible: monitorWin.toastVisible && monitorWin.streamErrorText.length === 0
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        radius: 6
                        color: "transparent"

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "close"
                            iconSize: 10
                            iconColor: monitorWin.cTextSec
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: monitorWin.toastVisible = false
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // 3. ÁREA CENTRAL BENTO (Adaptativa según viewMode)
            // -----------------------------------------------------------------
            ColumnLayout {
                id: contentStack
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                // =============================================================
                // CINTA COMPACTA DE DIAGNÓSTICO PSI Y OPTIMIZACIÓN (1 CLIC)
                // Visible únicamente en "all"
                // =============================================================
                Rectangle {
                    id: psiSmartStrip
                    visible: monitorWin.viewMode === "all"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: 10
                    color: monitorWin.cBar
                    border.width: 1
                    border.color: monitorWin.pressureState === "critical"
                        ? monitorWin.cDanger
                        : (monitorWin.pressureState === "elevated" ? monitorWin.cAccent : monitorWin.cBorder)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 8

                        // Badge de Salud
                        Rectangle {
                            Layout.preferredWidth: healthPillRow.implicitWidth + 14
                            Layout.preferredHeight: 24
                            radius: 7
                            color: monitorWin.pressureState === "critical"
                                ? Qt.rgba(monitorWin.cDanger.r, monitorWin.cDanger.g, monitorWin.cDanger.b, 0.20)
                                : (monitorWin.pressureState === "elevated" ? monitorWin.cAccentSoft : monitorWin.cMuted)
                            border.width: 1
                            border.color: monitorWin.pressureState === "critical"
                                ? monitorWin.cDanger
                                : (monitorWin.pressureState === "elevated" ? monitorWin.cAccent : monitorWin.cBorder)

                            Row {
                                id: healthPillRow
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: monitorWin.pressureState === "optimal" ? "shield-check" : "zap"
                                    iconSize: 11
                                    iconColor: monitorWin.healthToneColor(monitorWin.healthScore, monitorWin.pressureState)
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Salud " + monitorWin.healthScore + "/100 · " + monitorWin.pressureLabel(monitorWin.pressureState)
                                    color: monitorWin.healthToneColor(monitorWin.healthScore, monitorWin.pressureState)
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }

                        // Lecturas PSI compactas (10s some)
                        Text {
                            color: monitorWin.cTextSec
                            font.family: monitorWin.fMono
                            font.pixelSize: 10
                            text: monitorWin.psiSupported
                                ? ("PSI CPU " + monitorWin.psiCpuSome10.toFixed(1) + "% · RAM " + monitorWin.psiMemSome10.toFixed(1) + "% · E/S " + monitorWin.psiIoSome10.toFixed(1) + "%")
                                : "PSI no expuesto por kernel"
                        }

                        Text {
                            color: monitorWin.cTextMuted
                            font.family: monitorWin.fMono
                            font.pixelSize: 10
                            text: "·"
                        }

                        // Resumen inteligente / primer candidato
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            color: monitorWin.urgentSuggestionsCount > 0 ? monitorWin.cText : monitorWin.cTextSec
                            font.family: monitorWin.fUI
                            font.pixelSize: 11
                            font.weight: monitorWin.urgentSuggestionsCount > 0 ? Font.DemiBold : Font.Normal
                            text: {
                                const list = monitorWin.smartSuggestions || [];
                                if (list.length > 0) {
                                    return list[0].title + " (" + list[0].contextTag + ")";
                                }
                                return "Sin contención · Silicio: " + monitorWin.powerProfileLabel(monitorWin.activePowerProfile);
                            }
                        }

                        // Botón rápido 1 clic para la sugerencia principal urgente
                        Rectangle {
                            visible: monitorWin.urgentSuggestionsCount > 0 && (monitorWin.smartSuggestions || []).length > 0
                            Layout.preferredWidth: quickOptTxt.implicitWidth + 14
                            Layout.preferredHeight: 24
                            radius: 7
                            color: quickOptMouse.containsMouse ? monitorWin.cAccent : monitorWin.cAccentSoft
                            border.width: 1
                            border.color: monitorWin.cAccent

                            Text {
                                id: quickOptTxt
                                anchors.centerIn: parent
                                text: ((monitorWin.smartSuggestions || []).length > 0)
                                    ? monitorWin.smartSuggestions[0].actionLabel
                                    : "Optimizar"
                                color: quickOptMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cAccent
                                font.family: monitorWin.fMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                id: quickOptMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const list = monitorWin.smartSuggestions || [];
                                    if (list.length > 0) monitorWin.executeSuggestionItem(list[0]);
                                }
                            }
                        }

                        // Botón rápido Revertir si hay ajustes aplicados en sesión
                        Rectangle {
                            visible: (monitorWin.appliedOptimizations || []).length > 0
                            Layout.preferredWidth: quickRevTxt.implicitWidth + 14
                            Layout.preferredHeight: 24
                            radius: 7
                            color: quickRevMouse.containsMouse ? monitorWin.cElevated : monitorWin.cMuted
                            border.width: 1
                            border.color: monitorWin.cBorder

                            Text {
                                id: quickRevTxt
                                anchors.centerIn: parent
                                text: "Revertir (" + (monitorWin.appliedOptimizations || []).length + ")"
                                color: monitorWin.cText
                                font.family: monitorWin.fMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                id: quickRevMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: monitorWin.revertAllOptimizations()
                            }
                        }

                        // Botón para abrir vista [5] Optimización
                        Rectangle {
                            Layout.preferredWidth: openOptRow.implicitWidth + 14
                            Layout.preferredHeight: 24
                            radius: 7
                            color: openOptMouse.containsMouse ? monitorWin.cElevated : monitorWin.cCard
                            border.width: 1
                            border.color: openOptMouse.containsMouse ? monitorWin.cAccent : monitorWin.cBorder

                            Row {
                                id: openOptRow
                                anchors.centerIn: parent
                                spacing: 4

                                NimboIcon {
                                    name: "sparkles"
                                    iconSize: 11
                                    iconColor: monitorWin.cAccent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Diagnóstico (5)"
                                    color: monitorWin.cText
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: openOptMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: monitorWin.viewMode = "opt"
                            }
                        }
                    }
                }

                // =============================================================
                // BLOQUE BENTO DE SILICIO, MEMORIA, GPUs, RED Y DISCOS
                // Visible en "all" (mitad superior) y "silicon" (pantalla completa)
                // =============================================================
                RowLayout {
                    id: bentoRow
                    visible: monitorWin.viewMode === "all" || monitorWin.viewMode === "silicon"
                    Layout.fillWidth: true
                    Layout.fillHeight: monitorWin.viewMode === "silicon"
                    Layout.preferredHeight: monitorWin.viewMode === "silicon"
                        ? -1
                        : Math.max(218, Math.min(286, Math.round(rootScope.height * 0.35)))
                    spacing: 10

                    // ---------------------------------------------------------
                    // TARJETA 1: CPU + NÚCLEOS (Canvas 60 pts + Per-Core Bars)
                    // ---------------------------------------------------------
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 38
                        radius: monitorWin.cardRadius
                        color: monitorWin.cCard
                        border.width: 1
                        border.color: monitorWin.cBorder

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 11
                            spacing: 7

                            // Encabezado CPU
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                NimboIcon {
                                    name: "cpu"
                                    iconSize: 14
                                    iconColor: monitorWin.cAccent
                                }

                                Text {
                                    text: "CPU"
                                    color: monitorWin.cText
                                    font.family: monitorWin.fBrand
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: monitorWin.cpuModel + " (" + monitorWin.cpuThreads + "h)"
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fUI
                                    font.pixelSize: 10
                                }

                                Text {
                                    text: monitorWin.cpuUsagePct.toFixed(1).replace(".", ",") + "%"
                                    color: monitorWin.cpuUsagePct >= 80.0 ? monitorWin.cDanger : monitorWin.cAccent
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 15
                                    font.weight: Font.Black
                                }
                            }

                            // Cinta de métricas físicas: MHz, °C, W, Fans
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    radius: 6
                                    color: monitorWin.cMuted
                                    Layout.preferredWidth: freqLbl.implicitWidth + 10
                                    Layout.preferredHeight: 19

                                    Text {
                                        id: freqLbl
                                        anchors.centerIn: parent
                                        text: Math.round(monitorWin.cpuFreqMhz) + " MHz"
                                        color: monitorWin.cText
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                Rectangle {
                                    radius: 6
                                    color: monitorWin.cMuted
                                    Layout.preferredWidth: tempLbl.implicitWidth + 10
                                    Layout.preferredHeight: 19

                                    Text {
                                        id: tempLbl
                                        anchors.centerIn: parent
                                        text: monitorWin.formatTemp(monitorWin.cpuTempC)
                                        color: (monitorWin.cpuTempC !== null && Number(monitorWin.cpuTempC) >= 85)
                                            ? monitorWin.cDanger
                                            : monitorWin.cText
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                Rectangle {
                                    radius: 6
                                    color: monitorWin.cMuted
                                    Layout.preferredWidth: pwrLbl.implicitWidth + 10
                                    Layout.preferredHeight: 19

                                    Text {
                                        id: pwrLbl
                                        anchors.centerIn: parent
                                        text: monitorWin.formatWatts(monitorWin.packagePowerWatts)
                                        color: monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 130
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                    text: {
                                        const fl = monitorWin.fansList || [];
                                        if (fl.length === 0) return "Vent: --";
                                        const rpms = [];
                                        for (let i = 0; i < Math.min(2, fl.length); i++) {
                                            rpms.push(String(fl[i].rpm || 0));
                                        }
                                        return rpms.join(" / ") + " RPM";
                                    }
                                }
                            }

                            // Gráfica histórica CPU (60 puntos) en Canvas.Cooperative
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: monitorWin.viewMode === "silicon" ? 130 : 68
                                radius: 8
                                color: monitorWin.cMuted
                                border.width: 1
                                border.color: monitorWin.cBorder
                                clip: true

                                Canvas {
                                    id: cpuHistoryCanvas
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    renderStrategy: Canvas.Cooperative
                                    antialiasing: true
                                    opacity: 0.999

                                    readonly property color accentCol: monitorWin.cAccent
                                    readonly property color gridCol: monitorWin.cBorder
                                    onAccentColChanged: requestPaint()
                                    onGridColChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }

                                    onPaint: {
                                        const ctx = getContext("2d");
                                        const W = width;
                                        const H = height;
                                        ctx.clearRect(0, 0, W, H);
                                        if (W <= 4 || H <= 4) return;

                                        // Guías horizontales 25% / 50% / 75%
                                        ctx.strokeStyle = Qt.rgba(gridCol.r, gridCol.g, gridCol.b, 0.55).toString();
                                        ctx.lineWidth = 1;
                                        ctx.beginPath();
                                        for (let g = 1; g <= 3; g++) {
                                            const gy = Math.round((g / 4.0) * H);
                                            ctx.moveTo(0, gy);
                                            ctx.lineTo(W, gy);
                                        }
                                        ctx.stroke();

                                        const pts = monitorWin.cpuHistory || [];
                                        const n = pts.length;
                                        if (n < 2) return;

                                        ctx.beginPath();
                                        let lastX = 1;
                                        let lastY = H - 2;
                                        for (let i = 0; i < n; i++) {
                                            const px = (i / (n - 1)) * (W - 4) + 2;
                                            const v = Math.max(0.0, Math.min(100.0, Number(pts[i] || 0.0)));
                                            const py = (H - 3) - (v / 100.0) * (H - 7);
                                            if (i === 0) ctx.moveTo(px, py);
                                            else ctx.lineTo(px, py);
                                            lastX = px;
                                            lastY = py;
                                        }
                                        ctx.strokeStyle = accentCol.toString();
                                        ctx.lineWidth = 1.8;
                                        ctx.stroke();

                                        ctx.lineTo(W - 2, H - 2);
                                        ctx.lineTo(2, H - 2);
                                        ctx.closePath();
                                        ctx.fillStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.18).toString();
                                        ctx.fill();

                                        // Punto vivo actual
                                        ctx.beginPath();
                                        ctx.arc(lastX, lastY, 2.5, 0, Math.PI * 2, false);
                                        ctx.fillStyle = accentCol.toString();
                                        ctx.fill();
                                    }
                                }
                            }

                            // Barras por hilo lógico (per_core_pct)
                            Flickable {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentWidth: width
                                contentHeight: coreGrid.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                GridLayout {
                                    id: coreGrid
                                    width: parent.width
                                    columns: (monitorWin.perCorePct && monitorWin.perCorePct.length > 8) ? 4 : 2
                                    columnSpacing: 8
                                    rowSpacing: 4

                                    Repeater {
                                        model: (monitorWin.perCorePct && monitorWin.perCorePct.length > 0) ? monitorWin.perCorePct.length : 0
                                        delegate: Item {
                                            id: coreCell
                                            required property int index
                                            readonly property real pct: (monitorWin.perCorePct && coreCell.index >= 0 && coreCell.index < monitorWin.perCorePct.length)
                                                ? Math.max(0.0, Math.min(100.0, Number(monitorWin.perCorePct[coreCell.index] || 0.0)))
                                                : 0.0
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 16

                                            RowLayout {
                                                anchors.fill: parent
                                                spacing: 4

                                                Text {
                                                    Layout.preferredWidth: 20
                                                    text: "C" + coreCell.index
                                                    color: monitorWin.cTextSec
                                                    font.family: monitorWin.fMono
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 5
                                                    radius: 2.5
                                                    color: monitorWin.cMuted

                                                    Rectangle {
                                                        width: Math.max(2, parent.width * (coreCell.pct / 100.0))
                                                        height: parent.height
                                                        radius: 2.5
                                                        color: coreCell.pct >= 85.0
                                                            ? monitorWin.cDanger
                                                            : (coreCell.pct >= 55.0 ? monitorWin.cAccent : monitorWin.cAccentLight)
                                                    }
                                                }

                                                Text {
                                                    Layout.preferredWidth: 26
                                                    horizontalAlignment: Text.AlignRight
                                                    text: Math.round(coreCell.pct) + "%"
                                                    color: coreCell.pct >= 80.0 ? monitorWin.cAccent : monitorWin.cText
                                                    font.family: monitorWin.fMono
                                                    font.pixelSize: 9
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Detalle extendido de sensores de ventiladores en vista Silicio
                            RowLayout {
                                visible: monitorWin.viewMode === "silicon" && monitorWin.fansList.length > 0
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: "VENTILADORES:"
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    color: monitorWin.cText
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                    text: {
                                        const arr = monitorWin.fansList || [];
                                        const out = [];
                                        for (let i = 0; i < arr.length; i++) {
                                            out.push((arr[i].sensor || ("fan" + i)) + ": " + (arr[i].rpm || 0) + " RPM");
                                        }
                                        return out.join("  ·  ");
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // TARJETA 2: MEMORIA (RAM + Swap) + GPUs (iGPU + dGPU)
                    // ---------------------------------------------------------
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 32
                        radius: monitorWin.cardRadius
                        color: monitorWin.cCard
                        border.width: 1
                        border.color: monitorWin.cBorder

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 11
                            spacing: 7

                            // Encabezado RAM
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                NimboIcon {
                                    name: "memory"
                                    iconSize: 14
                                    iconColor: monitorWin.cAccent
                                }

                                Text {
                                    text: "MEMORIA"
                                    color: monitorWin.cText
                                    font.family: monitorWin.fBrand
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: monitorWin.formatMibHuman(monitorWin.memUsedMib) + " / " + monitorWin.formatMibHuman(monitorWin.memTotalMib)
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 10
                                }

                                Text {
                                    text: monitorWin.memPct.toFixed(1).replace(".", ",") + "%"
                                    color: monitorWin.memPct >= 85.0 ? monitorWin.cDanger : monitorWin.cAccent
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 14
                                    font.weight: Font.Black
                                }
                            }

                            // Barra segmentada RAM (Usada + Caché + Libre)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 8
                                radius: 4
                                color: monitorWin.cMuted
                                clip: true

                                readonly property real usedFrac: monitorWin.memTotalMib > 0
                                    ? Math.min(1.0, monitorWin.memUsedMib / monitorWin.memTotalMib)
                                    : 0.0
                                readonly property real cachedFrac: monitorWin.memTotalMib > 0
                                    ? Math.min(1.0 - usedFrac, monitorWin.memCachedMib / monitorWin.memTotalMib)
                                    : 0.0

                                Rectangle {
                                    id: memUsedSeg
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: Math.max(0, parent.width * parent.usedFrac)
                                    radius: 4
                                    color: monitorWin.cAccent
                                }

                                Rectangle {
                                    anchors.left: memUsedSeg.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: Math.max(0, parent.width * parent.cachedFrac)
                                    color: Qt.rgba(monitorWin.cAccent.r, monitorWin.cAccent.g, monitorWin.cAccent.b, 0.36)
                                }
                            }

                            // Desglose Usada / Caché / Libre + Swap
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: "Uso: " + monitorWin.formatMibHuman(monitorWin.memUsedMib)
                                    color: monitorWin.cText
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                }

                                Text {
                                    text: "Caché: " + monitorWin.formatMibHuman(monitorWin.memCachedMib)
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: "Disp: " + monitorWin.formatMibHuman(monitorWin.memAvailMib)
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                }
                            }

                            // Barra Swap
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "SWAP"
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 5
                                    radius: 2.5
                                    color: monitorWin.cMuted

                                    Rectangle {
                                        width: monitorWin.swapTotalMib > 0
                                            ? Math.max(2, parent.width * Math.min(1.0, monitorWin.swapPct / 100.0))
                                            : 0
                                        height: parent.height
                                        radius: 2.5
                                        color: monitorWin.cAccentLight
                                    }
                                }

                                Text {
                                    text: monitorWin.swapTotalMib > 0
                                        ? (monitorWin.formatMibHuman(monitorWin.swapUsedMib) + " (" + Math.round(monitorWin.swapPct) + "%)")
                                        : "Inactiva"
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: monitorWin.cBorder
                            }

                            // Tarjeta iGPU
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 54
                                radius: 9
                                color: monitorWin.cMuted
                                border.width: 1
                                border.color: monitorWin.cBorder

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        NimboIcon {
                                            name: "gpu"
                                            iconSize: 12
                                            iconColor: monitorWin.cAccent
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: "iGPU · " + monitorWin.igpuModel
                                            color: monitorWin.cText
                                            font.family: monitorWin.fUI
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }

                                        Text {
                                            text: monitorWin.formatTemp(monitorWin.gpuTempC)
                                            color: monitorWin.cTextSec
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                        }

                                        Text {
                                            text: Math.round(monitorWin.gpuUsagePct) + "%"
                                            color: monitorWin.cAccent
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 11
                                            font.weight: Font.Bold
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 4
                                        radius: 2
                                        color: monitorWin.cBar

                                        Rectangle {
                                            width: Math.max(2, parent.width * Math.min(1.0, monitorWin.gpuUsagePct / 100.0))
                                            height: parent.height
                                            radius: 2
                                            color: monitorWin.cAccent
                                        }
                                    }
                                }
                            }

                            // Tarjeta dGPU (Respeta D3cold sin despertar PCIe)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 62
                                radius: 9
                                color: monitorWin.cMuted
                                border.width: 1
                                border.color: monitorWin.cBorder

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        NimboIcon {
                                            name: "zap"
                                            iconSize: 12
                                            iconColor: monitorWin.isDgpuSuspended() ? monitorWin.cTextMuted : monitorWin.cAccent
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: monitorWin.dgpuPresent
                                                ? ("dGPU · " + monitorWin.dgpuName)
                                                : "dGPU · No detectada"
                                            color: monitorWin.cText
                                            font.family: monitorWin.fUI
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }

                                        Rectangle {
                                            visible: monitorWin.dgpuPresent
                                            radius: 5
                                            Layout.preferredWidth: dgpuStateLbl.implicitWidth + 10
                                            Layout.preferredHeight: 16
                                            color: monitorWin.isDgpuSuspended() ? monitorWin.cBar : monitorWin.cAccentSoft
                                            border.width: 1
                                            border.color: monitorWin.isDgpuSuspended() ? monitorWin.cBorder : monitorWin.cAccent

                                            Text {
                                                id: dgpuStateLbl
                                                anchors.centerIn: parent
                                                text: monitorWin.dgpuPowerState
                                                color: monitorWin.isDgpuSuspended() ? monitorWin.cTextSec : monitorWin.cAccent
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 8
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }

                                    RowLayout {
                                        visible: monitorWin.dgpuPresent
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            color: monitorWin.cTextSec
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                            text: monitorWin.isDgpuSuspended()
                                                ? "Suspendida en D3cold (ahorro energético)"
                                                : ("VRAM: " + Math.round(monitorWin.dgpuVramUsedMib) +
                                                    (monitorWin.dgpuVramTotalMib ? ("/" + Math.round(monitorWin.dgpuVramTotalMib) + " MiB") : " MiB") +
                                                    " · " + monitorWin.formatWatts(monitorWin.dgpuPowerWatts) +
                                                    " · " + monitorWin.formatTemp(monitorWin.dgpuTempC))
                                        }

                                        Text {
                                            visible: !monitorWin.isDgpuSuspended()
                                            text: Math.round(monitorWin.dgpuUsagePct) + "%"
                                            color: monitorWin.cAccent
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }
                                    }

                                    Rectangle {
                                        visible: monitorWin.dgpuPresent
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 4
                                        radius: 2
                                        color: monitorWin.cBar

                                        Rectangle {
                                            width: monitorWin.isDgpuSuspended()
                                                ? 0
                                                : Math.max(2, parent.width * Math.min(1.0, monitorWin.dgpuUsagePct / 100.0))
                                            height: parent.height
                                            radius: 2
                                            color: monitorWin.cAccentLight
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // TARJETA 3: RED (RX/TX Canvas + Totales) + DISCOS
                    // ---------------------------------------------------------
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 30
                        radius: monitorWin.cardRadius
                        color: monitorWin.cCard
                        border.width: 1
                        border.color: monitorWin.cBorder

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 11
                            spacing: 7

                            // Encabezado Red
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                NimboIcon {
                                    name: "network"
                                    iconSize: 14
                                    iconColor: monitorWin.cAccent
                                }

                                Text {
                                    text: "RED"
                                    color: monitorWin.cText
                                    font.family: monitorWin.fBrand
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }

                                Rectangle {
                                    radius: 5
                                    color: monitorWin.cMuted
                                    Layout.preferredWidth: ifaceLbl.implicitWidth + 10
                                    Layout.preferredHeight: 17

                                    Text {
                                        id: ifaceLbl
                                        anchors.centerIn: parent
                                        text: monitorWin.activeIface.length > 0 ? monitorWin.activeIface : "sin enlace"
                                        color: monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "↓ " + monitorWin.formatRateKibs(monitorWin.netRxKibs)
                                    color: monitorWin.cAccent
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }

                                Text {
                                    text: "↑ " + monitorWin.formatRateKibs(monitorWin.netTxKibs)
                                    color: monitorWin.cText
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }
                            }

                            // Acumulados MiB
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: "Total RX: " + monitorWin.formatMibHuman(monitorWin.netRxTotalMib)
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "Total TX: " + monitorWin.formatMibHuman(monitorWin.netTxTotalMib)
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                }
                            }

                            // Gráfica histórica RX/TX en Canvas.Cooperative
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: monitorWin.viewMode === "silicon" ? 120 : 62
                                radius: 8
                                color: monitorWin.cMuted
                                border.width: 1
                                border.color: monitorWin.cBorder
                                clip: true

                                Canvas {
                                    id: netHistoryCanvas
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    renderStrategy: Canvas.Cooperative
                                    antialiasing: true
                                    opacity: 0.999

                                    readonly property color accentCol: monitorWin.cAccent
                                    readonly property color txCol: monitorWin.cText
                                    readonly property color gridCol: monitorWin.cBorder
                                    onAccentColChanged: requestPaint()
                                    onTxColChanged: requestPaint()
                                    onGridColChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }

                                    onPaint: {
                                        const ctx = getContext("2d");
                                        const W = width;
                                        const H = height;
                                        ctx.clearRect(0, 0, W, H);
                                        if (W <= 4 || H <= 4) return;

                                        ctx.strokeStyle = Qt.rgba(gridCol.r, gridCol.g, gridCol.b, 0.55).toString();
                                        ctx.lineWidth = 1;
                                        ctx.beginPath();
                                        ctx.moveTo(0, Math.round(H * 0.5));
                                        ctx.lineTo(W, Math.round(H * 0.5));
                                        ctx.stroke();

                                        const rx = monitorWin.rxHistory || [];
                                        const tx = monitorWin.txHistory || [];
                                        const n = rx.length;
                                        if (n < 2) return;

                                        let maxVal = 32.0;
                                        for (let i = 0; i < n; i++) {
                                            const rv = Number(rx[i] || 0.0);
                                            const tv = Number(tx[i] || 0.0);
                                            if (rv > maxVal) maxVal = rv;
                                            if (tv > maxVal) maxVal = tv;
                                        }

                                        // RX en acento con área suave
                                        ctx.beginPath();
                                        for (let i = 0; i < n; i++) {
                                            const px = (i / (n - 1)) * (W - 4) + 2;
                                            const py = (H - 3) - Math.min(1.0, Number(rx[i] || 0.0) / maxVal) * (H - 7);
                                            if (i === 0) ctx.moveTo(px, py);
                                            else ctx.lineTo(px, py);
                                        }
                                        ctx.strokeStyle = accentCol.toString();
                                        ctx.lineWidth = 1.8;
                                        ctx.stroke();

                                        ctx.lineTo(W - 2, H - 2);
                                        ctx.lineTo(2, H - 2);
                                        ctx.closePath();
                                        ctx.fillStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.16).toString();
                                        ctx.fill();

                                        // TX en textPrimary contrastado
                                        if (tx.length >= 2) {
                                            ctx.beginPath();
                                            for (let j = 0; j < tx.length; j++) {
                                                const txX = (j / (tx.length - 1)) * (W - 4) + 2;
                                                const txY = (H - 3) - Math.min(1.0, Number(tx[j] || 0.0) / maxVal) * (H - 7);
                                                if (j === 0) ctx.moveTo(txX, txY);
                                                else ctx.lineTo(txX, txY);
                                            }
                                            ctx.strokeStyle = Qt.rgba(txCol.r, txCol.g, txCol.b, 0.78).toString();
                                            ctx.lineWidth = 1.3;
                                            ctx.stroke();
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: monitorWin.cBorder
                            }

                            // Encabezado Discos + I/O + NVMe °C
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                NimboIcon {
                                    name: "storage"
                                    iconSize: 13
                                    iconColor: monitorWin.cAccent
                                }

                                Text {
                                    text: "DISCOS"
                                    color: monitorWin.cText
                                    font.family: monitorWin.fBrand
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "L " + monitorWin.formatRateKibs(monitorWin.diskReadKibs) + " · E " + monitorWin.formatRateKibs(monitorWin.diskWriteKibs)
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                }

                                Text {
                                    visible: monitorWin.nvmeTempC !== null
                                    text: monitorWin.formatTemp(monitorWin.nvmeTempC)
                                    color: monitorWin.cAccent
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }

                            // Barras de particiones
                            Flickable {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentWidth: width
                                contentHeight: disksCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Column {
                                    id: disksCol
                                    width: parent.width
                                    spacing: 5

                                    Repeater {
                                        model: (monitorWin.disksList && monitorWin.disksList.length > 0) ? monitorWin.disksList.length : 0
                                        delegate: Column {
                                            id: diskItem
                                            required property int index
                                            readonly property var modelData: (monitorWin.disksList && diskItem.index >= 0 && diskItem.index < monitorWin.disksList.length)
                                                ? monitorWin.disksList[diskItem.index]
                                                : ({ mount: "", fs: "", used_gib: 0, total_gib: 0, pct: 0 })
                                            readonly property real dPct: Math.max(0.0, Math.min(100.0, Number(modelData.pct || 0.0)))
                                            width: disksCol.width
                                            spacing: 2

                                            RowLayout {
                                                width: parent.width
                                                spacing: 4

                                                Text {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideMiddle
                                                    text: String(diskItem.modelData.mount || "/") + " (" + String(diskItem.modelData.fs || "") + ")"
                                                    color: monitorWin.cText
                                                    font.family: monitorWin.fMono
                                                    font.pixelSize: 9
                                                    font.weight: Font.Medium
                                                }

                                                Text {
                                                    text: monitorWin.formatGib(diskItem.modelData.used_gib) + "/" + monitorWin.formatGib(diskItem.modelData.total_gib) + " · " + Math.round(diskItem.dPct) + "%"
                                                    color: diskItem.dPct >= 90.0 ? monitorWin.cDanger : monitorWin.cTextSec
                                                    font.family: monitorWin.fMono
                                                    font.pixelSize: 9
                                                }
                                            }

                                            Rectangle {
                                                width: parent.width
                                                height: 4
                                                radius: 2
                                                color: monitorWin.cMuted

                                                Rectangle {
                                                    width: Math.max(2, parent.width * (diskItem.dPct / 100.0))
                                                    height: parent.height
                                                    radius: 2
                                                    color: diskItem.dPct >= 90.0 ? monitorWin.cDanger : monitorWin.cAccent
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // VISTA "APPS ABIERTAS" (Cruce Hyprland Toplevels + Procesos)
                // =============================================================
                Rectangle {
                    visible: monitorWin.viewMode === "apps"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: monitorWin.cardRadius
                    color: monitorWin.cCard
                    border.width: 1
                    border.color: monitorWin.cBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            NimboIcon {
                                name: "monitor"
                                iconSize: 15
                                iconColor: monitorWin.cAccent
                            }

                            Text {
                                text: "VENTANAS Y APPS ABIERTAS EN HYPRLAND"
                                color: monitorWin.cText
                                font.family: monitorWin.fBrand
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }

                            Text {
                                Layout.fillWidth: true
                                text: monitorWin.openAppsList.length + " visibles" +
                                    (monitorWin.searchQuery.length > 0 ? (" (filtro: \"" + monitorWin.searchQuery + "\")") : "")
                                color: monitorWin.cTextSec
                                font.family: monitorWin.fMono
                                font.pixelSize: 10
                            }

                            Rectangle {
                                Layout.preferredWidth: refreshWinsRow.implicitWidth + 14
                                Layout.preferredHeight: 24
                                radius: 7
                                color: refreshWinsMouse.containsMouse ? monitorWin.cElevated : monitorWin.cMuted
                                border.width: 1
                                border.color: monitorWin.cBorder

                                Row {
                                    id: refreshWinsRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    NimboIcon {
                                        name: "refresh"
                                        iconSize: 11
                                        iconColor: monitorWin.cTextSec
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: "Sincronizar"
                                        color: monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: refreshWinsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: monitorWin.rebuildOpenAppsList()
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: monitorWin.cBorder
                        }

                        ListView {
                            id: openAppsView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 6
                            boundsBehavior: Flickable.StopAtBounds
                            highlightFollowsCurrentItem: false
                            currentIndex: -1
                            model: openAppsModel
                            onMovingChanged: if (moving) monitorWin.holdListsForNavigation()
                            onDraggingChanged: if (dragging) monitorWin.holdListsForNavigation()
                            onMovementStarted: monitorWin.holdListsForNavigation()
                            onContentYChanged: if (moving || dragging || flicking) monitorWin.holdListsForNavigation()

                            WheelHandler {
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                blocking: false
                                onWheel: event => {
                                    event.accepted = false;
                                    monitorWin.holdListsForNavigation();
                                }
                            }

                            delegate: Rectangle {
                                id: appRow
                                required property int index
                                readonly property var modelData: (monitorWin.openAppsList && appRow.index >= 0 && appRow.index < monitorWin.openAppsList.length)
                                    ? monitorWin.openAppsList[appRow.index]
                                    : ({
                                        appName: "", appKey: "", winTitle: "", wsLabel: "",
                                        monogram: "?", iconSource: "", isFocused: false, isFloating: false,
                                        matchedPid: 0, hasProcMetrics: false, cpuPct: 0, rssMib: 0, address: ""
                                    })
                                width: openAppsView.width
                                height: 54
                                radius: 10
                                color: modelData.isFocused
                                    ? monitorWin.cAccentSoft
                                    : (appRowMouse.containsMouse ? monitorWin.cElevated : monitorWin.cMuted)
                                border.width: 1
                                border.color: modelData.isFocused ? monitorWin.cAccent : monitorWin.cBorder

                                MouseArea {
                                    id: appRowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.NoButton
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    // Icono o monograma
                                    Rectangle {
                                        Layout.preferredWidth: 34
                                        Layout.preferredHeight: 34
                                        radius: 9
                                        color: monitorWin.cBar
                                        border.width: 1
                                        border.color: monitorWin.cBorder

                                        Image {
                                            id: appRowIcon
                                            anchors.centerIn: parent
                                            width: 22
                                            height: 22
                                            source: appRow.modelData.iconSource || ""
                                            visible: source.toString().length > 0 && status === Image.Ready
                                            smooth: true
                                            asynchronous: true
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: !appRowIcon.visible
                                            text: appRow.modelData.monogram
                                            color: monitorWin.cAccent
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 11
                                            font.weight: Font.Black
                                        }
                                    }

                                    // Workspace badge
                                    Rectangle {
                                        Layout.preferredWidth: Math.max(58, wsBadgeTxt.implicitWidth + 12)
                                        Layout.preferredHeight: 22
                                        radius: 6
                                        color: appRow.modelData.isFocused ? monitorWin.cAccent : monitorWin.cBar
                                        border.width: 1
                                        border.color: appRow.modelData.isFocused ? monitorWin.cAccent : monitorWin.cBorder

                                        Text {
                                            id: wsBadgeTxt
                                            anchors.centerIn: parent
                                            text: appRow.modelData.wsLabel
                                            color: appRow.modelData.isFocused ? monitorWin.cPureWhite : monitorWin.cText
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }

                                    // Nombre + Título + Clase
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                text: appRow.modelData.appName
                                                color: monitorWin.cText
                                                font.family: monitorWin.fUI
                                                font.pixelSize: 12
                                                font.weight: Font.Bold
                                            }

                                            Rectangle {
                                                visible: appRow.modelData.isFocused
                                                radius: 4
                                                Layout.preferredWidth: focusTagTxt.implicitWidth + 8
                                                Layout.preferredHeight: 15
                                                color: monitorWin.cAccent

                                                Text {
                                                    id: focusTagTxt
                                                    anchors.centerIn: parent
                                                    text: "ACTIVA"
                                                    color: monitorWin.cPureWhite
                                                    font.family: monitorWin.fMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            Rectangle {
                                                visible: appRow.modelData.isFloating
                                                radius: 4
                                                Layout.preferredWidth: floatTagTxt.implicitWidth + 8
                                                Layout.preferredHeight: 15
                                                color: monitorWin.cBar
                                                border.width: 1
                                                border.color: monitorWin.cBorder

                                                Text {
                                                    id: floatTagTxt
                                                    anchors.centerIn: parent
                                                    text: "FLOTANTE"
                                                    color: monitorWin.cTextSec
                                                    font.family: monitorWin.fMono
                                                    font.pixelSize: 8
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: appRow.modelData.appKey.length > 0 ? ("[" + appRow.modelData.appKey + "]") : ""
                                                color: monitorWin.cTextMuted
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 9
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: appRow.modelData.winTitle
                                            color: monitorWin.cTextSec
                                            font.family: monitorWin.fUI
                                            font.pixelSize: 10
                                        }
                                    }

                                    // Métricas del proceso asociado
                                    Column {
                                        Layout.preferredWidth: 126
                                        spacing: 2

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignRight
                                            text: appRow.modelData.matchedPid > 0
                                                ? ("PID " + appRow.modelData.matchedPid)
                                                : "PID --"
                                            color: monitorWin.cText
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignRight
                                            text: appRow.modelData.hasProcMetrics
                                                ? (appRow.modelData.cpuPct.toFixed(1) + "% · " + monitorWin.formatMibHuman(appRow.modelData.rssMib))
                                                : "Sin muestra en top"
                                            color: monitorWin.cTextSec
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                        }
                                    }

                                    // Botón Inspeccionar en Procesos si hay PID
                                    Rectangle {
                                        visible: appRow.modelData.matchedPid > 0
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: 7
                                        color: inspMouse.containsMouse ? monitorWin.cBar : "transparent"
                                        border.width: 1
                                        border.color: inspMouse.containsMouse ? monitorWin.cAccent : monitorWin.cBorder

                                        NimboIcon {
                                            anchors.centerIn: parent
                                            name: "eye"
                                            iconSize: 12
                                            iconColor: inspMouse.containsMouse ? monitorWin.cAccent : monitorWin.cTextSec
                                        }

                                        MouseArea {
                                            id: inspMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                monitorWin.selectedPid = appRow.modelData.matchedPid;
                                                monitorWin.updateSelectedProcessMeta();
                                                monitorWin.viewMode = "procs";
                                            }
                                        }
                                    }

                                    // Botón Enfocar Ventana
                                    Rectangle {
                                        Layout.preferredWidth: focusBtnRow.implicitWidth + 14
                                        Layout.preferredHeight: 28
                                        radius: 7
                                        color: focusBtnMouse.containsMouse ? monitorWin.cAccent : monitorWin.cAccentSoft
                                        border.width: 1
                                        border.color: monitorWin.cAccent

                                        Row {
                                            id: focusBtnRow
                                            anchors.centerIn: parent
                                            spacing: 4

                                            NimboIcon {
                                                name: "arrow-up-right"
                                                iconSize: 11
                                                iconColor: focusBtnMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cAccent
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: "Enfocar"
                                                color: focusBtnMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cAccent
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            id: focusBtnMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: monitorWin.focusWindowEntry(appRow.modelData.appKey, appRow.modelData.address)
                                        }
                                    }

                                    // Botón Cerrar Ventana
                                    Rectangle {
                                        Layout.preferredWidth: closeBtnRow.implicitWidth + 14
                                        Layout.preferredHeight: 28
                                        radius: 7
                                        color: closeWinBtnMouse.containsMouse
                                            ? monitorWin.cDanger
                                            : Qt.rgba(monitorWin.cDanger.r, monitorWin.cDanger.g, monitorWin.cDanger.b, 0.14)
                                        border.width: 1
                                        border.color: monitorWin.cDanger

                                        Row {
                                            id: closeBtnRow
                                            anchors.centerIn: parent
                                            spacing: 4

                                            NimboIcon {
                                                name: "close"
                                                iconSize: 10
                                                iconColor: closeWinBtnMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cDanger
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: "Cerrar"
                                                color: closeWinBtnMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cDanger
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            id: closeWinBtnMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: monitorWin.closeWindowEntry(appRow.modelData.address, appRow.modelData.appName)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // VISTA "OPTIMIZACIÓN" (Diagnóstico PSI + Sugerencias 1 Clic + Reversión)
                // =============================================================
                ColumnLayout {
                    id: optPanel
                    visible: monitorWin.viewMode === "opt"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Fila superior Bento: 3 Tarjetas PSI + Tarjeta Salud & Perfil de Silicio
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 158
                        spacing: 10

                        Repeater {
                            model: [
                                { id: "cpu", title: "PSI · CPU", icon: "cpu", warnAt: 8.0, critAt: 25.0 },
                                { id: "memory", title: "PSI · MEMORIA", icon: "memory", warnAt: 1.5, critAt: 10.0 },
                                { id: "io", title: "PSI · DISCO / E/S", icon: "storage", warnAt: 5.0, critAt: 12.0 }
                            ]
                            delegate: Rectangle {
                                id: psiCard
                                required property var modelData
                                readonly property string psiKind: String(modelData.id || "cpu")
                                readonly property real s10: psiKind === "cpu"
                                    ? monitorWin.psiCpuSome10
                                    : (psiKind === "memory" ? monitorWin.psiMemSome10 : monitorWin.psiIoSome10)
                                readonly property real s60: psiKind === "cpu"
                                    ? monitorWin.psiCpuSome60
                                    : (psiKind === "memory" ? monitorWin.psiMemSome60 : monitorWin.psiIoSome60)
                                readonly property real f10: psiKind === "cpu"
                                    ? monitorWin.psiCpuFull10
                                    : (psiKind === "memory" ? monitorWin.psiMemFull10 : monitorWin.psiIoFull10)
                                readonly property real f60: psiKind === "cpu"
                                    ? monitorWin.psiCpuFull60
                                    : (psiKind === "memory" ? monitorWin.psiMemFull60 : monitorWin.psiIoFull60)
                                readonly property string note: psiKind === "cpu"
                                    ? (monitorWin.cpuUsagePct.toFixed(1) + "% uso · " + monitorWin.formatTemp(monitorWin.cpuTempC))
                                    : (psiKind === "memory"
                                        ? (monitorWin.memPct.toFixed(1) + "% RAM · Swap " + monitorWin.swapPct.toFixed(1) + "%")
                                        : ("R " + monitorWin.formatRateKibs(monitorWin.diskReadKibs) + " · W " + monitorWin.formatRateKibs(monitorWin.diskWriteKibs)))
                                readonly property bool isCrit: s10 >= Number(modelData.critAt) || f10 >= 2.0
                                readonly property bool isWarn: !isCrit && s10 >= Number(modelData.warnAt)
                                readonly property color toneColor: isCrit
                                    ? monitorWin.cDanger
                                    : (isWarn ? monitorWin.cAccent : monitorWin.cTextSec)

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: monitorWin.cardRadius
                                color: monitorWin.cCard
                                border.width: 1
                                border.color: isCrit ? monitorWin.cDanger : (isWarn ? monitorWin.cAccent : monitorWin.cBorder)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 11
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        NimboIcon {
                                            name: psiCard.modelData.icon
                                            iconSize: 14
                                            iconColor: psiCard.isCrit ? monitorWin.cDanger : monitorWin.cAccent
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: psiCard.modelData.title
                                            color: monitorWin.cText
                                            font.family: monitorWin.fBrand
                                            font.pixelSize: 11
                                            font.weight: Font.Bold
                                        }

                                        Text {
                                            text: psiCard.isCrit ? "CRÍTICO" : (psiCard.isWarn ? "ELEVADO" : "FLUIDO")
                                            color: psiCard.isCrit ? monitorWin.cDanger : (psiCard.isWarn ? monitorWin.cAccent : monitorWin.cTextMuted)
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            text: psiCard.s10.toFixed(2) + "%"
                                            color: psiCard.isCrit ? monitorWin.cDanger : monitorWin.cText
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 20
                                            font.weight: Font.Black
                                        }

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                text: "some 10s · 60s " + psiCard.s60.toFixed(2) + "%"
                                                color: monitorWin.cTextSec
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 9
                                            }

                                            Text {
                                                text: "full 10s " + psiCard.f10.toFixed(2) + "% · 60s " + psiCard.f60.toFixed(2) + "%"
                                                color: monitorWin.cTextMuted
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 9
                                            }
                                        }
                                    }

                                    // Barra some avg10
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 6
                                        radius: 3
                                        color: monitorWin.cMuted

                                        Rectangle {
                                            height: parent.height
                                            radius: 3
                                            width: Math.max(4, parent.width * Math.min(1.0, psiCard.s10 / Math.max(10.0, Number(psiCard.modelData.critAt) * 1.4)))
                                            color: psiCard.isCrit ? monitorWin.cDanger : monitorWin.cAccent
                                        }
                                    }

                                    // Barra full avg10
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 4
                                        radius: 2
                                        color: monitorWin.cMuted

                                        Rectangle {
                                            height: parent.height
                                            radius: 2
                                            width: psiCard.f10 > 0 ? Math.max(4, parent.width * Math.min(1.0, psiCard.f10 / 25.0)) : 0
                                            color: monitorWin.cDanger
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: psiCard.note
                                        color: monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                    }
                                }
                            }
                        }

                        // Tarjeta 4: Salud Global + Perfil de Silicio (1 clic)
                        Rectangle {
                            Layout.preferredWidth: 295
                            Layout.fillHeight: true
                            radius: monitorWin.cardRadius
                            color: monitorWin.cCard
                            border.width: 1
                            border.color: monitorWin.pressureState === "critical" ? monitorWin.cDanger : monitorWin.cBorder

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 11
                                spacing: 7

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    NimboIcon {
                                        name: "zap"
                                        iconSize: 14
                                        iconColor: monitorWin.cAccent
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "SALUD Y SILICIO"
                                        color: monitorWin.cText
                                        font.family: monitorWin.fBrand
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                    }

                                    Text {
                                        text: monitorWin.healthScore + "/100"
                                        color: monitorWin.healthToneColor(monitorWin.healthScore, monitorWin.pressureState)
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 14
                                        font.weight: Font.Black
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: "Estado: " + monitorWin.pressureLabel(monitorWin.pressureState) + " · Cuello: " + monitorWin.bottleneckLabel(monitorWin.bottleneckKind)
                                    color: monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                }

                                Text {
                                    text: "Perfil energético (amd_pstate):"
                                    color: monitorWin.cTextMuted
                                    font.family: monitorWin.fUI
                                    font.pixelSize: 10
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5

                                    Repeater {
                                        model: [
                                            { id: "power-saver", label: "Ahorro" },
                                            { id: "balanced", label: "Equilibrado" },
                                            { id: "performance", label: "Rendimiento" }
                                        ]
                                        delegate: Rectangle {
                                            id: profBtn
                                            required property var modelData
                                            readonly property bool active: monitorWin.activePowerProfile === modelData.id
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            radius: 8
                                            color: active ? monitorWin.cAccent : (profMouse.containsMouse ? monitorWin.cElevated : monitorWin.cMuted)
                                            border.width: 1
                                            border.color: active ? monitorWin.cAccent : monitorWin.cBorder

                                            Text {
                                                anchors.centerIn: parent
                                                text: profBtn.modelData.label
                                                color: profBtn.active ? monitorWin.cPureWhite : monitorWin.cText
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                            }

                                            MouseArea {
                                                id: profMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: monitorWin.applyPowerProfileOpt(profBtn.modelData.id)
                                            }
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: monitorWin.optBusy
                                        ? "Aplicando ajuste de sistema..."
                                        : "Bajo demanda: 0 MB / 0% CPU al cerrar"
                                    color: monitorWin.optBusy ? monitorWin.cAccent : monitorWin.cTextMuted
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 9
                                }
                            }
                        }
                    }

                    // Área principal: Sugerencias inteligentes (izq) + Reversión en sesión (der)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10

                        // Columna izquierda: Sugerencias y candidatos bajo demanda
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: monitorWin.cardRadius
                            color: monitorWin.cCard
                            border.width: 1
                            border.color: monitorWin.cBorder

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    NimboIcon {
                                        name: "sparkles"
                                        iconSize: 15
                                        iconColor: monitorWin.cAccent
                                    }

                                    Text {
                                        text: "SUGERENCIAS INTELIGENTES A 1 CLIC"
                                        color: monitorWin.cText
                                        font.family: monitorWin.fBrand
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: "Ventana enfocada y procesos críticos de sesión protegidos"
                                        color: monitorWin.cTextMuted
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: suggCountLbl.implicitWidth + 14
                                        Layout.preferredHeight: 22
                                        radius: 7
                                        color: monitorWin.urgentSuggestionsCount > 0 ? monitorWin.cAccentSoft : monitorWin.cMuted
                                        border.width: 1
                                        border.color: monitorWin.urgentSuggestionsCount > 0 ? monitorWin.cAccent : monitorWin.cBorder

                                        Text {
                                            id: suggCountLbl
                                            anchors.centerIn: parent
                                            text: (monitorWin.smartSuggestions || []).length + " disponibles"
                                            color: monitorWin.urgentSuggestionsCount > 0 ? monitorWin.cAccent : monitorWin.cTextSec
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        visible: (monitorWin.smartSuggestions || []).length === 0

                                        NimboIcon {
                                            name: "shield-check"
                                            iconSize: 26
                                            iconColor: monitorWin.cAccent
                                            anchors.horizontalCenter: parent.horizontalCenter
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "Sistema sin contención ni procesos pesados sin optimizar"
                                            color: monitorWin.cText
                                            font.family: monitorWin.fUI
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "PSI CPU " + monitorWin.psiCpuSome10.toFixed(2) + "% · Memoria " + monitorWin.psiMemSome10.toFixed(2) + "% · E/S " + monitorWin.psiIoSome10.toFixed(2) + "%"
                                            color: monitorWin.cTextSec
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 10
                                        }
                                    }

                                    ListView {
                                        id: suggListView
                                        anchors.fill: parent
                                        clip: true
                                        spacing: 6
                                        boundsBehavior: Flickable.StopAtBounds
                                        highlightFollowsCurrentItem: false
                                        currentIndex: -1
                                        model: suggModel
                                        onMovingChanged: if (moving) monitorWin.holdListsForNavigation()
                                        onDraggingChanged: if (dragging) monitorWin.holdListsForNavigation()
                                        onMovementStarted: monitorWin.holdListsForNavigation()
                                        onContentYChanged: if (moving || dragging || flicking) monitorWin.holdListsForNavigation()

                                        WheelHandler {
                                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                            blocking: false
                                            onWheel: event => {
                                                event.accepted = false;
                                                monitorWin.holdListsForNavigation();
                                            }
                                        }

                                        delegate: Rectangle {
                                            id: suggCard
                                            required property int index
                                            readonly property var modelData: (monitorWin.smartSuggestions && suggCard.index >= 0 && suggCard.index < monitorWin.smartSuggestions.length)
                                                ? monitorWin.smartSuggestions[suggCard.index]
                                                : ({
                                                    id: "", severity: "info", category: "cpu", title: "",
                                                    detail: "", impact: "", action: "", pid: 0, procName: "",
                                                    targetValue: "", prevNice: 0, optional: true, contextTag: "",
                                                    hasWindow: false, winAddress: "", winAppKey: "", actionLabel: ""
                                                })
                                            readonly property bool isUrgent: !Boolean(modelData.optional)
                                            readonly property bool isCrit: String(modelData.severity || "") === "critical"

                                            width: suggListView.width
                                            height: 68
                                            radius: 10
                                            color: suggMouse.containsMouse ? monitorWin.cElevated : monitorWin.cBar
                                            border.width: 1
                                            border.color: isCrit ? monitorWin.cDanger : (isUrgent ? monitorWin.cAccent : monitorWin.cBorder)

                                            MouseArea {
                                                id: suggMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.NoButton
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                spacing: 10

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 3

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 6

                                                        Rectangle {
                                                            Layout.preferredWidth: sevBadgeTxt.implicitWidth + 10
                                                            Layout.preferredHeight: 16
                                                            radius: 4
                                                            color: suggCard.isCrit
                                                                ? Qt.rgba(monitorWin.cDanger.r, monitorWin.cDanger.g, monitorWin.cDanger.b, 0.22)
                                                                : (suggCard.isUrgent ? monitorWin.cAccentSoft : monitorWin.cMuted)
                                                            border.width: 1
                                                            border.color: suggCard.isCrit
                                                                ? monitorWin.cDanger
                                                                : (suggCard.isUrgent ? monitorWin.cAccent : monitorWin.cBorder)

                                                            Text {
                                                                id: sevBadgeTxt
                                                                anchors.centerIn: parent
                                                                text: suggCard.isCrit ? "CRÍTICO" : (suggCard.isUrgent ? "AVISO" : "BAJO DEMANDA")
                                                                color: suggCard.isCrit
                                                                    ? monitorWin.cDanger
                                                                    : (suggCard.isUrgent ? monitorWin.cAccent : monitorWin.cTextSec)
                                                                font.family: monitorWin.fMono
                                                                font.pixelSize: 8
                                                                font.weight: Font.Bold
                                                            }
                                                        }

                                                        Rectangle {
                                                            Layout.preferredWidth: ctxBadgeTxt.implicitWidth + 10
                                                            Layout.preferredHeight: 16
                                                            radius: 4
                                                            color: monitorWin.cCard
                                                            border.width: 1
                                                            border.color: monitorWin.cBorder

                                                            Text {
                                                                id: ctxBadgeTxt
                                                                anchors.centerIn: parent
                                                                text: suggCard.modelData.contextTag
                                                                color: monitorWin.cTextSec
                                                                font.family: monitorWin.fMono
                                                                font.pixelSize: 8
                                                            }
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            elide: Text.ElideRight
                                                            text: suggCard.modelData.title
                                                            color: monitorWin.cText
                                                            font.family: monitorWin.fUI
                                                            font.pixelSize: 11
                                                            font.weight: Font.Bold
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        elide: Text.ElideRight
                                                        text: suggCard.modelData.detail + " · " + suggCard.modelData.impact
                                                        color: monitorWin.cTextSec
                                                        font.family: monitorWin.fMono
                                                        font.pixelSize: 9
                                                    }
                                                }

                                                // Botón secundario Enfocar si tiene ventana
                                                Rectangle {
                                                    visible: Boolean(suggCard.modelData.hasWindow)
                                                    Layout.preferredWidth: 28
                                                    Layout.preferredHeight: 28
                                                    radius: 7
                                                    color: suggFocusMouse.containsMouse ? monitorWin.cElevated : monitorWin.cMuted
                                                    border.width: 1
                                                    border.color: monitorWin.cBorder

                                                    NimboIcon {
                                                        anchors.centerIn: parent
                                                        name: "arrow-up-right"
                                                        iconSize: 12
                                                        iconColor: monitorWin.cTextSec
                                                    }

                                                    MouseArea {
                                                        id: suggFocusMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: monitorWin.focusWindowEntry(suggCard.modelData.winAppKey, suggCard.modelData.winAddress)
                                                    }
                                                }

                                                // Botón 1 clic Aplicar acción sugerida
                                                Rectangle {
                                                    id: applyActBtn
                                                    readonly property bool isTermAct: String(suggCard.modelData.action || "") === "term"
                                                    Layout.preferredWidth: applyActTxt.implicitWidth + 18
                                                    Layout.preferredHeight: 28
                                                    radius: 8
                                                    color: applyActMouse.containsMouse
                                                        ? (applyActBtn.isTermAct ? monitorWin.cDanger : monitorWin.cAccent)
                                                        : (applyActBtn.isTermAct
                                                            ? Qt.rgba(monitorWin.cDanger.r, monitorWin.cDanger.g, monitorWin.cDanger.b, 0.16)
                                                            : monitorWin.cAccentSoft)
                                                    border.width: 1
                                                    border.color: applyActBtn.isTermAct ? monitorWin.cDanger : monitorWin.cAccent

                                                    Text {
                                                        id: applyActTxt
                                                        anchors.centerIn: parent
                                                        text: suggCard.modelData.actionLabel
                                                        color: applyActMouse.containsMouse
                                                            ? monitorWin.cPureWhite
                                                            : (applyActBtn.isTermAct ? monitorWin.cDanger : monitorWin.cAccent)
                                                        font.family: monitorWin.fMono
                                                        font.pixelSize: 9
                                                        font.weight: Font.Bold
                                                    }

                                                    MouseArea {
                                                        id: applyActMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: monitorWin.executeSuggestionItem(suggCard.modelData)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Columna derecha: Ajustes Aplicados en Sesión (Reversión a 1 Clic)
                        Rectangle {
                            Layout.preferredWidth: 335
                            Layout.fillHeight: true
                            radius: monitorWin.cardRadius
                            color: monitorWin.cCard
                            border.width: 1
                            border.color: monitorWin.cBorder

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    NimboIcon {
                                        name: "undo"
                                        iconSize: 14
                                        iconColor: monitorWin.cAccent
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "AJUSTES EN SESIÓN"
                                        color: monitorWin.cText
                                        font.family: monitorWin.fBrand
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                    }

                                    Rectangle {
                                        visible: (monitorWin.appliedOptimizations || []).length > 0
                                        Layout.preferredWidth: revAllTxt.implicitWidth + 14
                                        Layout.preferredHeight: 22
                                        radius: 7
                                        color: revAllMouse.containsMouse ? monitorWin.cAccent : monitorWin.cAccentSoft
                                        border.width: 1
                                        border.color: monitorWin.cAccent

                                        Text {
                                            id: revAllTxt
                                            anchors.centerIn: parent
                                            text: "Revertir todo"
                                            color: revAllMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cAccent
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }

                                        MouseArea {
                                            id: revAllMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: monitorWin.revertAllOptimizations()
                                        }
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Column {
                                        anchors.centerIn: parent
                                        width: parent.width - 24
                                        spacing: 6
                                        visible: (monitorWin.appliedOptimizations || []).length === 0

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            wrapMode: Text.WordWrap
                                            text: "Sin ajustes aplicados en esta sesión."
                                            color: monitorWin.cTextSec
                                            font.family: monitorWin.fUI
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                        }

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            wrapMode: Text.WordWrap
                                            text: "Cada modo Eco (+10 nice / ionice idle) o cambio de perfil puede revertirse aquí con 1 clic."
                                            color: monitorWin.cTextMuted
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                        }
                                    }

                                    ListView {
                                        id: appliedListView
                                        anchors.fill: parent
                                        clip: true
                                        spacing: 6
                                        boundsBehavior: Flickable.StopAtBounds
                                        highlightFollowsCurrentItem: false
                                        currentIndex: -1
                                        model: monitorWin.appliedOptimizations

                                        delegate: Rectangle {
                                            id: appliedRow
                                            required property var modelData
                                            required property int index

                                            width: appliedListView.width
                                            height: 54
                                            radius: 9
                                            color: monitorWin.cBar
                                            border.width: 1
                                            border.color: monitorWin.cBorder

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 8
                                                spacing: 8

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 2

                                                    Text {
                                                        Layout.fillWidth: true
                                                        elide: Text.ElideRight
                                                        text: appliedRow.modelData.label
                                                        color: monitorWin.cText
                                                        font.family: monitorWin.fUI
                                                        font.pixelSize: 10
                                                        font.weight: Font.Bold
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        elide: Text.ElideRight
                                                        text: appliedRow.modelData.action === "eco"
                                                            ? ("Original: nice " + appliedRow.modelData.prevNice)
                                                            : ("Perfil previo: " + monitorWin.powerProfileLabel(appliedRow.modelData.prevProfile))
                                                        color: monitorWin.cTextSec
                                                        font.family: monitorWin.fMono
                                                        font.pixelSize: 9
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.preferredWidth: revOneTxt.implicitWidth + 14
                                                    Layout.preferredHeight: 24
                                                    radius: 7
                                                    color: revOneMouse.containsMouse ? monitorWin.cElevated : monitorWin.cMuted
                                                    border.width: 1
                                                    border.color: revOneMouse.containsMouse ? monitorWin.cAccent : monitorWin.cBorder

                                                    Text {
                                                        id: revOneTxt
                                                        anchors.centerIn: parent
                                                        text: "Revertir"
                                                        color: monitorWin.cText
                                                        font.family: monitorWin.fMono
                                                        font.pixelSize: 9
                                                        font.weight: Font.Bold
                                                    }

                                                    MouseArea {
                                                        id: revOneMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: monitorWin.revertOptimizationByKey(appliedRow.modelData.key)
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

                // =============================================================
                // VISTA "PROCESOS" (Sección inferior en "all" y completa en "procs")
                // =============================================================
                Rectangle {
                    id: procsPanel
                    visible: monitorWin.viewMode === "all" || monitorWin.viewMode === "procs"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: monitorWin.cardRadius
                    color: monitorWin.cCard
                    border.width: 1
                    border.color: monitorWin.cBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        // Cabecera de columnas ordenables
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 7
                            color: monitorWin.cMuted
                            border.width: 1
                            border.color: monitorWin.cBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                // PID
                                Item {
                                    Layout.preferredWidth: 66
                                    Layout.fillHeight: true

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        text: "PID" + (monitorWin.uiSortKey === "pid" ? (monitorWin.uiSortDesc ? " ▼" : " ▲") : "")
                                        color: monitorWin.uiSortKey === "pid" ? monitorWin.cAccent : monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: monitorWin.applySortKey("pid")
                                    }
                                }

                                // Proceso
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        text: "PROCESO" + (monitorWin.uiSortKey === "name" ? (monitorWin.uiSortDesc ? " ▼" : " ▲") : "")
                                        color: monitorWin.uiSortKey === "name" ? monitorWin.cAccent : monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: monitorWin.applySortKey("name")
                                    }
                                }

                                // Estado
                                Item {
                                    Layout.preferredWidth: 84
                                    Layout.fillHeight: true

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        text: "ESTADO" + (monitorWin.uiSortKey === "state" ? (monitorWin.uiSortDesc ? " ▼" : " ▲") : "")
                                        color: monitorWin.uiSortKey === "state" ? monitorWin.cAccent : monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: monitorWin.applySortKey("state")
                                    }
                                }

                                // Hilos
                                Item {
                                    Layout.preferredWidth: 62
                                    Layout.fillHeight: true

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.right: parent.right
                                        text: "HILOS" + (monitorWin.uiSortKey === "threads" ? (monitorWin.uiSortDesc ? " ▼" : " ▲") : "")
                                        color: monitorWin.uiSortKey === "threads" ? monitorWin.cAccent : monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: monitorWin.applySortKey("threads")
                                    }
                                }

                                // RAM MiB
                                Item {
                                    Layout.preferredWidth: 96
                                    Layout.fillHeight: true

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.right: parent.right
                                        text: "RAM MiB" + (monitorWin.uiSortKey === "rss" ? (monitorWin.uiSortDesc ? " ▼" : " ▲") : "")
                                        color: monitorWin.uiSortKey === "rss" ? monitorWin.cAccent : monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: monitorWin.applySortKey("rss")
                                    }
                                }

                                // CPU %
                                Item {
                                    Layout.preferredWidth: 74
                                    Layout.fillHeight: true

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.right: parent.right
                                        text: "CPU %" + (monitorWin.uiSortKey === "cpu" ? (monitorWin.uiSortDesc ? " ▼" : " ▲") : "")
                                        color: monitorWin.uiSortKey === "cpu" ? monitorWin.cAccent : monitorWin.cTextSec
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: monitorWin.applySortKey("cpu")
                                    }
                                }
                            }
                        }

                        // Lista de procesos
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                anchors.centerIn: parent
                                visible: procModel.count === 0
                                text: monitorWin.frameCount === 0
                                    ? "Iniciando flujo de telemetría (nimbo monitor stream)..."
                                    : "Sin procesos que coincidan con el filtro."
                                color: monitorWin.cTextSec
                                font.family: monitorWin.fMono
                                font.pixelSize: 11
                            }

                            ListView {
                                id: procListView
                                anchors.fill: parent
                                clip: true
                                spacing: 2
                                boundsBehavior: Flickable.StopAtBounds
                                highlightFollowsCurrentItem: false
                                currentIndex: -1
                                model: procModel
                                onMovingChanged: if (moving) monitorWin.holdListsForNavigation()
                                onDraggingChanged: if (dragging) monitorWin.holdListsForNavigation()
                                onMovementStarted: monitorWin.holdListsForNavigation()
                                onContentYChanged: if (moving || dragging || flicking) monitorWin.holdListsForNavigation()

                                WheelHandler {
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                    blocking: false
                                    onWheel: event => {
                                        event.accepted = false;
                                        monitorWin.holdListsForNavigation();
                                    }
                                }

                                delegate: Rectangle {
                                    id: procRow
                                    required property int index
                                    required property int pid
                                    required property string name
                                    required property string cmdline
                                    required property string stateCode
                                    required property int niceVal
                                    required property int threads
                                    required property real cpuPct
                                    required property real rssMib
                                    required property real vmRssMib
                                    required property bool mine
                                    required property bool isProtected
                                    required property bool hasWindow
                                    required property string winAddress
                                    required property string winAppKey
                                    required property real barRatio

                                    readonly property bool isSelected: monitorWin.selectedPid === pid

                                    width: procListView.width
                                    height: 28
                                    radius: 6
                                    color: isSelected
                                        ? monitorWin.cAccentSoft
                                        : (procRowMouse.containsMouse ? monitorWin.cElevated : (index % 2 === 0 ? monitorWin.cBar : "transparent"))
                                    border.width: isSelected ? 1 : 0
                                    border.color: monitorWin.cAccent

                                    // Barra proporcional sutil en el fondo de la fila
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 1
                                        anchors.leftMargin: 2
                                        height: 2
                                        width: Math.max(4, (parent.width - 4) * procRow.barRatio)
                                        radius: 1
                                        color: procRow.isSelected
                                            ? monitorWin.cAccent
                                            : Qt.rgba(monitorWin.cAccent.r, monitorWin.cAccent.g, monitorWin.cAccent.b, 0.42)
                                    }

                                    MouseArea {
                                        id: procRowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            monitorWin.selectedPid = procRow.pid;
                                            monitorWin.killConfirmPid = -1;
                                            monitorWin.updateSelectedProcessMeta();
                                            rootScope.forceActiveFocus();
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        // PID
                                        Text {
                                            Layout.preferredWidth: 66
                                            text: String(procRow.pid)
                                            color: procRow.isSelected ? monitorWin.cAccent : monitorWin.cTextSec
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 10
                                            font.weight: procRow.isSelected ? Font.Bold : Font.Medium
                                        }

                                        // Nombre + Badges + Cmdline
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                text: procRow.name
                                                color: monitorWin.cText
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                            }

                                            Rectangle {
                                                visible: procRow.isProtected
                                                radius: 4
                                                Layout.preferredWidth: protBadgeTxt.implicitWidth + 8
                                                Layout.preferredHeight: 14
                                                color: monitorWin.cMuted
                                                border.width: 1
                                                border.color: monitorWin.cBorder

                                                Text {
                                                    id: protBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: "PROT"
                                                    color: monitorWin.cTextSec
                                                    font.family: monitorWin.fMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            Rectangle {
                                                visible: procRow.hasWindow
                                                radius: 4
                                                Layout.preferredWidth: winBadgeTxt.implicitWidth + 8
                                                Layout.preferredHeight: 14
                                                color: monitorWin.cAccentSoft
                                                border.width: 1
                                                border.color: monitorWin.cAccent

                                                Text {
                                                    id: winBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: "WIN"
                                                    color: monitorWin.cAccent
                                                    font.family: monitorWin.fMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            Rectangle {
                                                visible: procRow.niceVal >= 5
                                                radius: 4
                                                Layout.preferredWidth: ecoBadgeTxt.implicitWidth + 8
                                                Layout.preferredHeight: 14
                                                color: Qt.rgba(monitorWin.cAccentLight.r, monitorWin.cAccentLight.g, monitorWin.cAccentLight.b, 0.16)
                                                border.width: 1
                                                border.color: monitorWin.cAccentLight

                                                Text {
                                                    id: ecoBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: "ECO +" + procRow.niceVal
                                                    color: monitorWin.cAccentLight
                                                    font.family: monitorWin.fMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: procRow.cmdline
                                                color: monitorWin.cTextMuted
                                                font.family: monitorWin.fMono
                                                font.pixelSize: 9
                                            }
                                        }

                                        // Estado
                                        Text {
                                            Layout.preferredWidth: 84
                                            text: monitorWin.stateShortLabel(procRow.stateCode)
                                            color: procRow.stateCode === "R"
                                                ? monitorWin.cAccent
                                                : (procRow.stateCode === "T" ? monitorWin.cDanger : monitorWin.cTextSec)
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                            font.weight: procRow.stateCode === "R" ? Font.Bold : Font.Normal
                                        }

                                        // Hilos
                                        Text {
                                            Layout.preferredWidth: 62
                                            horizontalAlignment: Text.AlignRight
                                            text: String(procRow.threads)
                                            color: monitorWin.cTextSec
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 10
                                        }

                                        // RAM MiB
                                        Text {
                                            Layout.preferredWidth: 96
                                            horizontalAlignment: Text.AlignRight
                                            text: procRow.rssMib.toFixed(1).replace(".", ",") + " MiB"
                                            color: monitorWin.cText
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                        }

                                        // CPU %
                                        Text {
                                            Layout.preferredWidth: 74
                                            horizontalAlignment: Text.AlignRight
                                            text: procRow.cpuPct.toFixed(1).replace(".", ",") + "%"
                                            color: procRow.cpuPct >= 25.0
                                                ? monitorWin.cAccent
                                                : (procRow.cpuPct >= 5.0 ? monitorWin.cText : monitorWin.cTextSec)
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 10
                                            font.weight: procRow.cpuPct >= 5.0 ? Font.Bold : Font.Normal
                                        }
                                    }
                                }
                            }

                            // Barra de desplazamiento visual ligera (4 px)
                            Rectangle {
                                id: procScrollTrack
                                visible: procListView.contentHeight > procListView.height && procListView.height > 20
                                anchors.right: parent.right
                                anchors.rightMargin: 1
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 2
                                anchors.bottomMargin: 2
                                width: 4
                                radius: 2
                                color: Qt.rgba(monitorWin.cBorder.r, monitorWin.cBorder.g, monitorWin.cBorder.b, 0.35)

                                readonly property real thumbH: Math.max(24, procScrollTrack.height * Math.min(1.0, procListView.height / Math.max(1.0, procListView.contentHeight)))
                                readonly property real maxScroll: Math.max(1.0, procListView.contentHeight - procListView.height)
                                readonly property real scrollFrac: Math.max(0.0, Math.min(1.0, procListView.contentY / procScrollTrack.maxScroll))

                                Rectangle {
                                    width: parent.width
                                    height: procScrollTrack.thumbH
                                    y: (procScrollTrack.height - procScrollTrack.thumbH) * procScrollTrack.scrollFrac
                                    radius: 2
                                    color: monitorWin.listScrollHold
                                        ? monitorWin.cAccent
                                        : Qt.rgba(monitorWin.cAccent.r, monitorWin.cAccent.g, monitorWin.cAccent.b, 0.65)
                                }
                            }
                        }

                        // Barra inferior de acciones sobre el PID seleccionado + atajos
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: 8
                            color: monitorWin.cBar
                            border.width: 1
                            border.color: monitorWin.cBorder

                            readonly property var selProc: monitorWin.selectedProcess
                            readonly property var selWin: monitorWin.selectedProcessWindow
                            readonly property bool hasSel: selProc !== null
                            readonly property bool isProt: Boolean(selProc && selProc["protected"])
                            readonly property bool isMine: Boolean(selProc && selProc.mine)
                            readonly property bool canSignal: hasSel && !isProt && isMine
                            readonly property bool isStopped: Boolean(selProc && String(selProc.state || "").charAt(0).toUpperCase() === "T")
                            readonly property int selNice: selProc ? Number(selProc.nice || 0) : 0
                            readonly property bool isEcoActive: selNice >= 5
                            readonly property bool confirmKillArmed: hasSel && monitorWin.killConfirmPid === Number(selProc.pid)

                            RowLayout {
                                id: actionBarRow
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                spacing: 8

                                // Info del PID seleccionado o atajos
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    color: actionBarParent.hasSel ? monitorWin.cText : monitorWin.cTextSec
                                    font.family: monitorWin.fMono
                                    font.pixelSize: 10
                                    text: {
                                        if (!actionBarParent.hasSel) {
                                            return "Atajos: / buscar · c CPU · m RAM · p PID · n Nombre · Space pausa · 1-5 vistas · q cerrar";
                                        }
                                        const p = actionBarParent.selProc;
                                        let suffix = "";
                                        if (actionBarParent.isProt) suffix = " · [PROTEGIDO: señales bloqueadas]";
                                        else if (!actionBarParent.isMine) suffix = " · [Otro usuario: solo lectura]";
                                        const niceTag = actionBarParent.selNice !== 0
                                            ? (" · nice " + (actionBarParent.selNice > 0 ? "+" : "") + actionBarParent.selNice)
                                            : "";
                                        return "PID " + p.pid + " · " + p.name + " · " +
                                            Number(p.cpu_pct || 0).toFixed(1) + "% CPU · " +
                                            Number(p.rss_mib || 0).toFixed(1) + " MiB" + niceTag + suffix;
                                    }
                                }

                                // Botón Enfocar Ventana (solo si hay toplevel Hyprland asociado)
                                Rectangle {
                                    visible: actionBarParent.selWin !== null
                                    Layout.preferredWidth: focusSelRow.implicitWidth + 14
                                    Layout.preferredHeight: 26
                                    radius: 7
                                    color: focusSelMouse.containsMouse ? monitorWin.cAccent : monitorWin.cAccentSoft
                                    border.width: 1
                                    border.color: monitorWin.cAccent

                                    Row {
                                        id: focusSelRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        NimboIcon {
                                            name: "arrow-up-right"
                                            iconSize: 11
                                            iconColor: focusSelMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cAccent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: "Enfocar Ventana"
                                            color: focusSelMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cAccent
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: focusSelMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const w = actionBarParent.selWin;
                                            if (w) monitorWin.focusWindowEntry(w.appKey, w.address);
                                        }
                                    }
                                }

                                // Botón Modo Eco (+10 nice / ionice idle) o Restaurar Prioridad
                                Rectangle {
                                    opacity: actionBarParent.canSignal && !monitorWin.optBusy ? 1.0 : 0.42
                                    Layout.preferredWidth: ecoBtnRow.implicitWidth + 14
                                    Layout.preferredHeight: 26
                                    radius: 7
                                    color: actionBarParent.isEcoActive
                                        ? ((actionBarParent.canSignal && ecoActMouse.containsMouse) ? monitorWin.cAccent : monitorWin.cAccentSoft)
                                        : ((actionBarParent.canSignal && ecoActMouse.containsMouse) ? monitorWin.cElevated : monitorWin.cMuted)
                                    border.width: 1
                                    border.color: actionBarParent.isEcoActive ? monitorWin.cAccent : monitorWin.cBorder

                                    Row {
                                        id: ecoBtnRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        NimboIcon {
                                            name: actionBarParent.isEcoActive ? "undo" : "zap"
                                            iconSize: 10
                                            iconColor: actionBarParent.isEcoActive
                                                ? (ecoActMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cAccent)
                                                : monitorWin.cAccentLight
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: actionBarParent.isEcoActive ? "Prioridad 0" : "Modo Eco +10"
                                            color: actionBarParent.isEcoActive
                                                ? (ecoActMouse.containsMouse ? monitorWin.cPureWhite : monitorWin.cAccent)
                                                : monitorWin.cText
                                            font.family: monitorWin.fMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: ecoActMouse
                                        anchors.fill: parent
                                        enabled: actionBarParent.canSignal && !monitorWin.optBusy
                                        hoverEnabled: true
                                        cursorShape: (actionBarParent.canSignal && !monitorWin.optBusy) ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            const p = actionBarParent.selProc;
                                            if (!p) return;
                                            const targetPid = Number(p.pid);
                                            const pName = String(p.name || "");
                                            if (actionBarParent.isEcoActive) {
                                                const rec = monitorWin.findAppliedOpt("pid:" + targetPid);
                                                const targetNice = rec ? Number(rec.prevNice || 0) : 0;
                                                monitorWin.restoreProcessPriority(targetPid, pName, targetNice);
                                            } else {
                                                monitorWin.applyProcessEco(targetPid, pName, Number(p.nice || 0));
                                            }
                                        }
                                    }
                                }

                                // Botón Terminar (TERM)
                                Rectangle {
                                    opacity: actionBarParent.canSignal ? 1.0 : 0.42
                                    Layout.preferredWidth: termTxt.implicitWidth + 14
                                    Layout.preferredHeight: 26
                                    radius: 7
                                    color: (actionBarParent.canSignal && termMouse.containsMouse) ? monitorWin.cElevated : monitorWin.cMuted
                                    border.width: 1
                                    border.color: monitorWin.cBorder

                                    Text {
                                        id: termTxt
                                        anchors.centerIn: parent
                                        text: "Terminar TERM"
                                        color: monitorWin.cText
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: termMouse
                                        anchors.fill: parent
                                        enabled: actionBarParent.canSignal
                                        hoverEnabled: true
                                        cursorShape: actionBarParent.canSignal ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            const p = actionBarParent.selProc;
                                            if (p) monitorWin.sendProcessSignal(Number(p.pid), "TERM", String(p.name || ""));
                                        }
                                    }
                                }

                                // Botón Pausar/Reanudar (STOP/CONT)
                                Rectangle {
                                    opacity: actionBarParent.canSignal ? 1.0 : 0.42
                                    Layout.preferredWidth: stopTxt.implicitWidth + 14
                                    Layout.preferredHeight: 26
                                    radius: 7
                                    color: (actionBarParent.canSignal && stopMouse.containsMouse) ? monitorWin.cElevated : monitorWin.cMuted
                                    border.width: 1
                                    border.color: monitorWin.cBorder

                                    Text {
                                        id: stopTxt
                                        anchors.centerIn: parent
                                        text: actionBarParent.isStopped ? "Reanudar CONT" : "Pausar STOP"
                                        color: monitorWin.cText
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: stopMouse
                                        anchors.fill: parent
                                        enabled: actionBarParent.canSignal
                                        hoverEnabled: true
                                        cursorShape: actionBarParent.canSignal ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            const p = actionBarParent.selProc;
                                            if (p) {
                                                const sig = actionBarParent.isStopped ? "CONT" : "STOP";
                                                monitorWin.sendProcessSignal(Number(p.pid), sig, String(p.name || ""));
                                            }
                                        }
                                    }
                                }

                                // Botón Forzar KILL (confirmación en 2 pasos)
                                Rectangle {
                                    opacity: actionBarParent.canSignal ? 1.0 : 0.42
                                    Layout.preferredWidth: killTxt.implicitWidth + 16
                                    Layout.preferredHeight: 26
                                    radius: 7
                                    color: actionBarParent.confirmKillArmed
                                        ? monitorWin.cDanger
                                        : ((actionBarParent.canSignal && killMouse.containsMouse)
                                            ? Qt.rgba(monitorWin.cDanger.r, monitorWin.cDanger.g, monitorWin.cDanger.b, 0.22)
                                            : monitorWin.cMuted)
                                    border.width: 1
                                    border.color: actionBarParent.canSignal ? monitorWin.cDanger : monitorWin.cBorder

                                    Text {
                                        id: killTxt
                                        anchors.centerIn: parent
                                        text: actionBarParent.confirmKillArmed ? "¿Confirmar KILL?" : "Forzar KILL"
                                        color: actionBarParent.confirmKillArmed ? monitorWin.cPureWhite : monitorWin.cDanger
                                        font.family: monitorWin.fMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: killMouse
                                        anchors.fill: parent
                                        enabled: actionBarParent.canSignal
                                        hoverEnabled: true
                                        cursorShape: actionBarParent.canSignal ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            const p = actionBarParent.selProc;
                                            if (!p) return;
                                            const targetPid = Number(p.pid);
                                            if (monitorWin.killConfirmPid !== targetPid) {
                                                monitorWin.killConfirmPid = targetPid;
                                                killConfirmTimer.restart();
                                            } else {
                                                monitorWin.killConfirmPid = -1;
                                                killConfirmTimer.stop();
                                                monitorWin.sendProcessSignal(targetPid, "KILL", String(p.name || ""));
                                            }
                                        }
                                    }
                                }
                            }

                            id: actionBarParent
                        }
                    }
                }
            }
        }
    }
}
