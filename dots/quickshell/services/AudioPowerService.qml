import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // ESPECTRO DE AUDIO PIPEWIRE EN TIEMPO REAL (ON-DEMAND, ZERO HUELLAS)
    // =========================================================================
    property var audioSpectrumBins: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property real audioVuLeft: 0.0
    property real audioVuRight: 0.0
    property real audioBassLevel: 0.0
    property real audioMidLevel: 0.0
    property real audioHighLevel: 0.0
    property real audioPeakDb: -60.0
    property bool audioSpectrumActive: false
    property int audioBeatEpoch: 0

    readonly property bool shouldRunAudioSpectrum: (theme && theme.shellReady)
        && !sessionLocked
        && (theme.activeOverlay === "sub_sound"
            || (theme.widgetMediaEnabled && (theme.mediaPlaying || (audioAppStreams && audioAppStreams.length > 0))))

    function _resetAudioSpectrumState() {
        audioSpectrumBins = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0];
        audioVuLeft = 0.0;
        audioVuRight = 0.0;
        audioBassLevel = 0.0;
        audioMidLevel = 0.0;
        audioHighLevel = 0.0;
        audioPeakDb = -60.0;
        audioSpectrumActive = false;
    }

    function _syncAudioSpectrumProcess() {
        if (shouldRunAudioSpectrum) {
            if (!audioSpectrumProc.running && !audioSpectrumRestartTimer.running) {
                audioSpectrumProc.running = true;
            }
        } else {
            audioSpectrumRestartTimer.stop();
            if (audioSpectrumProc.running) {
                audioSpectrumProc.running = false;
            }
            _resetAudioSpectrumState();
        }
    }

    onShouldRunAudioSpectrumChanged: _syncAudioSpectrumProcess()

    property var audioSpectrumRestartTimer: Timer {
        interval: 1500
        repeat: false
        onTriggered: {
            if (svc.shouldRunAudioSpectrum && !svc.audioSpectrumProc.running) {
                svc.audioSpectrumProc.running = true;
            }
        }
    }

    property var audioSpectrumProc: Process {
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; exec nimbo spectrum --bins 24 --fps 30"
        ]
        running: false
        Component.onCompleted: svc._syncAudioSpectrumProcess()
        stdout: SplitParser {
            onRead: line => {
                if (!svc.shouldRunAudioSpectrum) return;
                const raw = String(line || "").trim();
                if (raw.length === 0 || raw.charAt(0) !== "{") return;
                try {
                    const obj = JSON.parse(raw);
                    if (!obj || typeof obj !== "object") return;
                    const act = Boolean(obj.active);
                    svc.audioSpectrumActive = act;
                    if (Array.isArray(obj.bins) && obj.bins.length > 0) {
                        svc.audioSpectrumBins = obj.bins;
                    }
                    svc.audioVuLeft = act ? Math.max(0.0, Math.min(1.0, Number(obj.vu_l) || 0.0)) : 0.0;
                    svc.audioVuRight = act ? Math.max(0.0, Math.min(1.0, Number(obj.vu_r) || 0.0)) : 0.0;
                    svc.audioBassLevel = act ? Math.max(0.0, Math.min(1.0, Number(obj.bass) || 0.0)) : 0.0;
                    svc.audioMidLevel = act ? Math.max(0.0, Math.min(1.0, Number(obj.mid) || 0.0)) : 0.0;
                    svc.audioHighLevel = act ? Math.max(0.0, Math.min(1.0, Number(obj.high) || 0.0)) : 0.0;
                    svc.audioPeakDb = Number.isFinite(Number(obj.peak_db)) ? Number(obj.peak_db) : -60.0;
                    if (act && Boolean(obj.beat)) {
                        svc.audioBeatEpoch = svc.audioBeatEpoch + 1;
                    }
                } catch (e) {}
            }
        }
        onExited: {
            svc._resetAudioSpectrumState();
            if (svc.shouldRunAudioSpectrum) {
                svc.audioSpectrumRestartTimer.restart();
            }
        }
    }

    // =========================================================================
    // 3. AUDIO PIPEWIRE EN VIVO (100% Reactivo C++ vía Quickshell.Services.Pipewire)
    // Sin almacenar punteros QObject PwNode en arrays JS ni rastrear streams efímeros en PwObjectTracker
    // =========================================================================
    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property var audioSource: Pipewire.defaultAudioSource

    property var pwTracker: PwObjectTracker {
        objects: {
            const tracked = [];
            if (Pipewire.defaultAudioSink) tracked.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource !== Pipewire.defaultAudioSink) {
                tracked.push(Pipewire.defaultAudioSource);
            }
            return tracked;
        }
    }

    property bool audioOverampEnabled: false
    onAudioOverampEnabledChanged: { if (theme) theme.scheduleSaveConfig(); }
    property int audioBalance: 0          // -100 (Izquierda) .. 0 (Centro) .. +100 (Derecha)
    property int audioQuantum: 0          // 0 (Auto) | 256 (5.3ms) | 512 (10.6ms) | 1024 (21.3ms)
    property bool micLoopbackActive: false
    property string audioActionFeedback: ""
    property string _fallbackDefaultSinkName: ""
    property string _fallbackDefaultSourceName: ""
    readonly property string defaultSinkIdName: (audioSink && audioSink.name) ? String(audioSink.name) : _fallbackDefaultSinkName
    readonly property string defaultSourceIdName: (audioSource && audioSource.name) ? String(audioSource.name) : _fallbackDefaultSourceName
    onDefaultSinkIdNameChanged: {
        if (!theme) return;
        if (!theme.osdBootSettled || theme._loadingConfig) {
            theme._lastOsdSinkId = defaultSinkIdName;
            theme._lastOsdVolPct = volumePct;
            theme._lastOsdAudioMuted = audioMuted;
            return;
        }
        if (defaultSinkIdName && defaultSinkIdName !== theme._lastOsdSinkId) {
            theme._lastOsdSinkId = defaultSinkIdName;
            theme._lastOsdVolPct = volumePct;
            theme._lastOsdAudioMuted = audioMuted;
            if (theme.activeOverlay !== "sub_sound" && theme.activeOverlay !== "control") {
                theme._emitVolumeOsd();
            }
        }
    }

    property var _fallbackAudioSinks: []
    property var _fallbackAudioSources: []
    property var _fallbackAudioAppStreams: []

    readonly property var audioSinks: {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        const defName = defaultSinkIdName;
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || n.isStream || !n.isSink) continue;
            const props = n.properties || ({});
            const mClass = String(props["media.class"] || "");
            if (mClass.indexOf("Internal") !== -1) continue;
            const name = String(n.name || "");
            const desc = String(n.description || n.nickname || name);
            const audioObj = n.audio || null;
            const isDef = (audioSink && n === audioSink) || (defName.length > 0 && name === defName);
            const vol = (audioObj && !isNaN(audioObj.volume)) ? Math.round(audioObj.volume * 100) : (isDef ? volumePct : 100);
            const mute = audioObj ? Boolean(audioObj.muted) : (isDef ? audioMuted : false);
            const isBt = name.indexOf("bluez") !== -1 || desc.toLowerCase().indexOf("buds") !== -1;
            out.push({
                index: Number(n.id || 0),
                name: name,
                description: desc,
                icon: isBt ? "headphones" : "volume",
                transport: isBt ? "Bluetooth Audio · 48 kHz" : "ALSA HiFi Estéreo · 48 kHz",
                vol: vol,
                volume: vol,
                mute: mute,
                isDefault: isDef
            });
        }
        return out.length > 0 ? out : (_fallbackAudioSinks || []);
    }

    readonly property var audioSources: {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        const defName = defaultSourceIdName;
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || n.isStream || n.isSink) continue;
            const name = String(n.name || "");
            if (name.indexOf(".monitor") !== -1) continue;
            const props = n.properties || ({});
            const mClass = String(props["media.class"] || "");
            if (mClass.indexOf("Internal") !== -1) continue;
            if (mClass.length > 0 && mClass.indexOf("Audio/Source") === -1) continue;
            const desc = String(n.description || n.nickname || name);
            const audioObj = n.audio || null;
            const isDef = (audioSource && n === audioSource) || (defName.length > 0 && name === defName);
            const vol = (audioObj && !isNaN(audioObj.volume)) ? Math.round(audioObj.volume * 100) : (isDef ? micVolumePct : 80);
            const mute = audioObj ? Boolean(audioObj.muted) : (isDef ? micMuted : false);
            const isBt = name.indexOf("bluez") !== -1;
            out.push({
                index: Number(n.id || 0),
                name: name,
                description: desc,
                icon: isBt ? "headphones" : "mic",
                transport: isBt ? "Bluetooth HFP/mSBC · 48 kHz" : (name.indexOf("Mic1") !== -1 ? "Matriz Digital Interna · 48 kHz" : "Entrada Analógica Estéreo · 48 kHz"),
                vol: vol,
                volume: vol,
                mute: mute,
                isDefault: isDef
            });
        }
        return out.length > 0 ? out : (_fallbackAudioSources || []);
    }

    readonly property var audioAppStreams: {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        if (nodes.length === 0 && !Pipewire.ready) return _fallbackAudioAppStreams || [];
        const lgs = (Pipewire.linkGroups && Pipewire.linkGroups.values) ? Pipewire.linkGroups.values : [];
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.isStream || !n.isSink) continue;
            const props = n.properties || ({});
            const mClass = String(props["media.class"] || "");
            if (mClass.indexOf("Internal") !== -1) continue;
            if (mClass.length > 0 && mClass.indexOf("Audio") === -1 && !n.audio) continue;
            const app = String(props["application.name"] || props["node.name"] || n.description || n.name || "Aplicación");
            if (app === "speech-dispatcher-dummy") continue;
            const media = String(props["media.name"] || n.nickname || "Audio activo");
            const audioObj = n.audio || null;
            const vol = (audioObj && !isNaN(audioObj.volume)) ? Math.round(audioObj.volume * 100) : 100;
            const mute = Boolean(audioObj && audioObj.muted);
            let sinkIdx = audioSink ? Number(audioSink.id || 0) : 0;
            let sinkLabel = audioSinkName;
            for (let g = 0; g < lgs.length; g++) {
                const lg = lgs[g];
                const tgt = lg ? lg.target : null;
                if (lg && lg.source === n && tgt && !tgt.isStream && tgt.isSink) {
                    sinkIdx = Number(tgt.id || 0);
                    sinkLabel = String(tgt.description || tgt.nickname || tgt.name || audioSinkName);
                    break;
                }
            }
            out.push({
                index: Number(n.id || 0),
                app: app,
                media: media,
                mute: mute,
                vol: vol,
                sinkIndex: sinkIdx,
                sinkDesc: sinkLabel
            });
        }
        return out;
    }

    readonly property int volumePct: {
        if (audioSink && audioSink.audio && !isNaN(audioSink.audio.volume)) {
            return Math.round(audioSink.audio.volume * 100);
        }
        return 64;
    }
    onVolumePctChanged: {
        if (!theme) return;
        if (!theme.osdBootSettled || theme._loadingConfig) {
            theme._lastOsdVolPct = volumePct;
            return;
        }
        if (volumePct !== theme._lastOsdVolPct) {
            theme._lastOsdVolPct = volumePct;
            if (theme.activeOverlay !== "sub_sound" && theme.activeOverlay !== "control") {
                theme._emitVolumeOsd();
            }
        }
    }
    readonly property int audioVolume: volumePct

    readonly property bool audioMuted: audioSink && audioSink.audio ? audioSink.audio.muted : false
    onAudioMutedChanged: {
        if (!theme) return;
        if (!theme.osdBootSettled || theme._loadingConfig) {
            theme._lastOsdAudioMuted = audioMuted;
            return;
        }
        if (audioMuted !== theme._lastOsdAudioMuted) {
            theme._lastOsdAudioMuted = audioMuted;
            theme._lastOsdVolPct = volumePct;
            if (theme.activeOverlay !== "sub_sound" && theme.activeOverlay !== "control") {
                theme._emitVolumeOsd();
            }
        }
    }
    readonly property int volumeBars: {
        if (audioMuted || volumePct <= 0) return 0;
        if (volumePct <= 33) return 1;
        if (volumePct <= 66) return 2;
        return 3;
    }
    readonly property string volumeIconName: {
        if (audioMuted) return "volume-x";
        return "volume-" + volumeBars;
    }
    readonly property string audioSinkName: {
        if (audioSink && audioSink.description) return audioSink.description;
        if (audioSink && audioSink.nickname) return audioSink.nickname;
        return "Altavoces HiFi";
    }
    readonly property bool isBluetoothSinkActive: {
        const lower = audioSinkName.toLowerCase();
        return lower.indexOf("buds") !== -1 || lower.indexOf("bluetooth") !== -1 || lower.indexOf("airpods") !== -1 || lower.indexOf("sony") !== -1 || defaultSinkIdName.indexOf("bluez") !== -1;
    }

    readonly property int micVolumePct: {
        if (audioSource && audioSource.audio && !isNaN(audioSource.audio.volume)) {
            return Math.round(audioSource.audio.volume * 100);
        }
        return 80;
    }
    onMicVolumePctChanged: {
        if (!theme) return;
        if (!theme.osdBootSettled || theme._loadingConfig) {
            theme._lastOsdMicVolPct = micVolumePct;
            return;
        }
        if (micVolumePct !== theme._lastOsdMicVolPct) {
            theme._lastOsdMicVolPct = micVolumePct;
            if (theme.activeOverlay !== "sub_sound" && theme.activeOverlay !== "control") {
                theme._emitMicOsd(true);
            }
        }
    }
    readonly property int micVolume: micVolumePct
    readonly property bool micMuted: audioSource && audioSource.audio ? audioSource.audio.muted : false
    onMicMutedChanged: {
        if (!theme) return;
        if (!theme.osdBootSettled || theme._loadingConfig) {
            theme._lastOsdMicMuted = micMuted;
            return;
        }
        if (micMuted !== theme._lastOsdMicMuted) {
            theme._lastOsdMicMuted = micMuted;
            if (theme.activeOverlay !== "sub_sound" && theme.activeOverlay !== "control") {
                theme._emitMicOsd(false);
            }
        }
    }
    readonly property string audioSourceName: {
        if (audioSource && audioSource.description) return audioSource.description;
        if (audioSource && audioSource.nickname) return audioSource.nickname;
        return "Micrófono integrado";
    }

    property var audioFeedbackTimer: Timer {
        interval: 3200
        repeat: false
        onTriggered: svc.audioActionFeedback = ""
    }

    function showAudioFeedback(msg) {
        audioActionFeedback = msg;
        audioFeedbackTimer.restart();
    }

    function _findPwNodeById(targetId) {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        for (let i = 0; i < nodes.length; i++) {
            if (nodes[i] && nodes[i].id === targetId) return nodes[i];
        }
        return null;
    }

    function _findPwNodeByName(targetName, wantSink) {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n && !n.isStream && n.isSink === wantSink && n.name === targetName) return n;
        }
        return null;
    }

    function setVolumePct(pct) {
        const maxLimit = audioOverampEnabled ? 150 : 100;
        const clamped = Math.max(0, Math.min(maxLimit, Math.round(pct)));
        if (audioSink && audioSink.audio) {
            audioSink.audio.volume = clamped / 100.0;
        } else {
            Quickshell.execDetached(["pactl", "set-sink-volume", "@DEFAULT_SINK@", clamped + "%"]);
        }
    }
    function setAudioVolume(pct) { setVolumePct(pct); }

    function toggleMute() {
        const nextMuted = (audioSink && audioSink.audio) ? !audioSink.audio.muted : !audioMuted;
        if (audioSink && audioSink.audio) {
            audioSink.audio.muted = nextMuted;
        } else {
            Quickshell.execDetached(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"]);
            const vIcon = nextMuted ? "volume-x" : ((volumePct || 0) < 34 ? "volume-1" : ((volumePct || 0) <= 100 ? "volume-2" : "volume-3"));
            if (theme) theme.triggerOsd("volume", vIcon, nextMuted ? "Audio silenciado" : "Volumen", audioSinkName || "Salida de audio", volumePct || 0, audioOverampEnabled ? 150 : 100, true, nextMuted, "");
        }
    }
    function toggleAudioMute() { toggleMute(); }

    function setMicVolumePct(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        if (audioSource && audioSource.audio) {
            audioSource.audio.volume = clamped / 100.0;
        } else {
            Quickshell.execDetached(["pactl", "set-source-volume", "@DEFAULT_SOURCE@", clamped + "%"]);
        }
    }

    function toggleMicMute() {
        const nextMicMuted = (audioSource && audioSource.audio) ? !audioSource.audio.muted : !micMuted;
        if (audioSource && audioSource.audio) {
            audioSource.audio.muted = nextMicMuted;
        } else {
            Quickshell.execDetached(["pactl", "set-source-mute", "@DEFAULT_SOURCE@", "toggle"]);
            if (theme) theme.triggerOsd("mic", nextMicMuted ? "mic-off" : "mic", nextMicMuted ? "Micrófono silenciado" : "Micrófono activo", audioSourceName || "Entrada de voz", 0, 100, false, nextMicMuted, "");
        }
    }

    function refreshAudioDevices() {
        if (Pipewire.ready && Pipewire.nodes && Pipewire.nodes.values && Pipewire.nodes.values.length > 0) return;
        audioInfoProc.running = true;
    }

    function selectAudioSink(sinkName, desc) {
        if (!sinkName) return;
        showAudioFeedback("Salida activa: " + (desc || sinkName));
        const targetNode = _findPwNodeByName(sinkName, true);
        if (targetNode) {
            Pipewire.preferredDefaultAudioSink = targetNode;
            return;
        }
        _fallbackDefaultSinkName = sinkName;
        Quickshell.execDetached([
            "sh", "-c",
            "pactl set-default-sink \"$1\"; pactl list short sink-inputs 2>/dev/null | awk '{print $1}' | while read -r sid; do pactl move-sink-input \"$sid\" \"$1\" 2>/dev/null || true; done",
            "--",
            String(sinkName)
        ]);
        audioPostActionTimer.restart();
    }

    function selectAudioSource(sourceName, desc) {
        if (!sourceName) return;
        showAudioFeedback("Micrófono activo: " + (desc || sourceName));
        const targetNode = _findPwNodeByName(sourceName, false);
        if (targetNode) {
            Pipewire.preferredDefaultAudioSource = targetNode;
            return;
        }
        _fallbackDefaultSourceName = sourceName;
        Quickshell.execDetached(["pactl", "set-default-source", String(sourceName)]);
        audioPostActionTimer.restart();
    }

    function setAppStreamVolume(streamIdx, pct) {
        const maxLimit = audioOverampEnabled ? 150 : 100;
        const clamped = Math.max(0, Math.min(maxLimit, Math.round(pct)));
        const node = _findPwNodeById(streamIdx);
        if (node && node.audio) {
            node.audio.volume = clamped / 100.0;
            return;
        }
        Quickshell.execDetached(["pactl", "set-sink-input-volume", String(streamIdx), clamped + "%"]);
    }

    function toggleAppStreamMute(streamIdx) {
        const node = _findPwNodeById(streamIdx);
        if (node && node.audio) {
            node.audio.muted = !node.audio.muted;
            return;
        }
        Quickshell.execDetached(["pactl", "set-sink-input-mute", String(streamIdx), "toggle"]);
        audioPostActionTimer.restart();
    }

    function setSinkVolumeByName(sinkName, pct) {
        if (!sinkName) return;
        const maxLimit = audioOverampEnabled ? 150 : 100;
        const clamped = Math.max(0, Math.min(maxLimit, Math.round(pct)));
        const node = _findPwNodeByName(sinkName, true);
        if (node && node.audio) {
            node.audio.volume = clamped / 100.0;
            return;
        }
        if (sinkName === defaultSinkIdName) {
            setVolumePct(clamped);
        } else {
            Quickshell.execDetached(["pactl", "set-sink-volume", String(sinkName), clamped + "%"]);
        }
    }

    function toggleSinkMuteByName(sinkName) {
        if (!sinkName) return;
        const node = _findPwNodeByName(sinkName, true);
        if (node && node.audio) {
            node.audio.muted = !node.audio.muted;
            return;
        }
        if (sinkName === defaultSinkIdName) {
            toggleMute();
        } else {
            Quickshell.execDetached(["pactl", "set-sink-mute", String(sinkName), "toggle"]);
            audioPostActionTimer.restart();
        }
    }

    function toggleSourceMuteByName(sourceName) {
        if (!sourceName) return;
        const node = _findPwNodeByName(sourceName, false);
        if (node && node.audio) {
            node.audio.muted = !node.audio.muted;
            return;
        }
        if (sourceName === defaultSourceIdName) {
            toggleMicMute();
        } else {
            Quickshell.execDetached(["pactl", "set-source-mute", String(sourceName), "toggle"]);
            audioPostActionTimer.restart();
        }
    }

    function moveAppStreamToNextSink(streamIdx, currentSinkIdx, appName) {
        if (!audioSinks || audioSinks.length < 2) {
            showAudioFeedback("Solo hay 1 salida disponible");
            return;
        }
        let curPos = 0;
        for (let i = 0; i < audioSinks.length; i++) {
            if (audioSinks[i].index === currentSinkIdx) {
                curPos = i;
                break;
            }
        }
        const targetSink = audioSinks[(curPos + 1) % audioSinks.length];
        if (!targetSink) return;
        showAudioFeedback((appName || "App") + " → " + targetSink.description);
        if (Pipewire.ready) {
            Quickshell.execDetached([
                "pw-metadata", "-n", "default", String(streamIdx), "target.object", String(targetSink.name)
            ]);
        } else {
            Quickshell.execDetached(["pactl", "move-sink-input", String(streamIdx), String(targetSink.name)]);
            audioPostActionTimer.restart();
        }
    }

    function resetAllAppStreamsVolume() {
        const streams = audioAppStreams || [];
        for (let j = 0; j < streams.length; j++) {
            const item = streams[j];
            if (!item || !item.index) continue;
            const liveNode = _findPwNodeById(item.index);
            if (liveNode && liveNode.audio) {
                liveNode.audio.muted = false;
                liveNode.audio.volume = 1.0;
            } else {
                Quickshell.execDetached(["sh", "-c", "pactl set-sink-input-mute \"$1\" 0 && pactl set-sink-input-volume \"$1\" 100%", "--", String(item.index)]);
            }
        }
        if (!Pipewire.ready) {
            audioPostActionTimer.restart();
        }
        showAudioFeedback("Todos los flujos normalizados a 100% (0 dB)");
    }

    function setAudioBalance(bal) {
        const clamped = Math.max(-100, Math.min(100, Math.round(bal)));
        audioBalance = clamped;
        const base = volumePct;
        const leftPct = clamped <= 0 ? base : Math.max(0, Math.round(base * (100 - clamped) / 100.0));
        const rightPct = clamped >= 0 ? base : Math.max(0, Math.round(base * (100 + clamped) / 100.0));
        if (audioSink && audioSink.audio && audioSink.audio.volumes && audioSink.audio.volumes.length === 2) {
            audioSink.audio.volumes = [leftPct / 100.0, rightPct / 100.0];
            return;
        }
        Quickshell.execDetached(["pactl", "set-sink-volume", "@DEFAULT_SINK@", leftPct + "%", rightPct + "%"]);
    }

    function setPipewireQuantum(q) {
        audioQuantum = q;
        const label = q === 0 ? "Automático (Dinámico)" : (q + " muestras (" + (q / 48.0).toFixed(1).replace(".", ",") + " ms)");
        showAudioFeedback("Quantum PipeWire: " + label);
        Quickshell.execDetached(["sh", "-c", "pw-metadata -n settings 0 clock.force-quantum \"$1\" >/dev/null 2>&1 || true", "--", String(parseInt(q, 10) || 0)]);
    }

    function toggleMicLoopback() {
        micLoopbackActive = !micLoopbackActive;
        if (micLoopbackActive) {
            showAudioFeedback("Monitor de micrófono activado (baja latencia)");
            Quickshell.execDetached(["sh", "-c", "pactl load-module module-loopback latency_msec=20 >/dev/null 2>&1 || true"]);
        } else {
            showAudioFeedback("Monitor de micrófono desactivado");
            Quickshell.execDetached(["sh", "-c", "pactl unload-module module-loopback >/dev/null 2>&1 || true"]);
        }
    }

    function testStereoChannel(side) {
        const ch = side === "left" ? "1" : "2";
        showAudioFeedback(side === "left" ? "Probando canal Izquierdo (L)..." : "Probando canal Derecho (R)...");
        Quickshell.execDetached(["sh", "-c", "speaker-test -c 2 -t sine -f 440 -l 1 -p 1000 -s \"$1\" >/dev/null 2>&1 || true", "--", ch]);
    }

    property var audioPostActionTimer: Timer {
        interval: 350
        repeat: false
        onTriggered: svc.refreshAudioDevices()
    }

    // Fallback exclusivo cuando Pipewire C++ aún no está listo (0 ejecuciones en operación normal)
    property var audioInfoProc: Process {
        property var sinkBuf: []
        property var sourceBuf: []
        property var streamBuf: []
        onStarted: {
            sinkBuf = [];
            sourceBuf = [];
            streamBuf = [];
        }
        command: [
            "sh", "-c",
            "DEF_SINK=$(pactl get-default-sink 2>/dev/null); " +
            "DEF_SRC=$(pactl get-default-source 2>/dev/null); " +
            "printf 'DEFS|%s|%s\\n' \"$DEF_SINK\" \"$DEF_SRC\"; " +
            "pactl -f json list sinks 2>/dev/null | jq -r '.[] | \"SINK|\\(.index)|\\(.name)|\\(.description)|\\(.mute)|\\((.volume | to_entries[0].value.value_percent // \"0%\") | sub(\"%\";\"\"))|\"' 2>/dev/null; " +
            "pactl -f json list sources 2>/dev/null | jq -r '.[] | select(.name | endswith(\".monitor\") | not) | \"SRC|\\(.index)|\\(.name)|\\(.description)|\\(.mute)|\\((.volume | to_entries[0].value.value_percent // \"0%\") | sub(\"%\";\"\"))|\"' 2>/dev/null; " +
            "pactl -f json list sink-inputs 2>/dev/null | jq -r '.[] | select((.properties[\"application.name\"] // \"\") != \"speech-dispatcher-dummy\") | \"STRM|\\(.index)|\\(.properties[\"application.name\"] // .properties[\"node.name\"] // \"Aplicación\")|\\(.properties[\"media.name\"] // \"Audio activo\")|\\(.mute)|\\((.volume | to_entries[0].value.value_percent // \"100%\") | sub(\"%\";\"\"))|\\(.sink // 0)|\"' 2>/dev/null"
        ]
        running: false
        onExited: {
            if (svc.audioInfoProc.sinkBuf.length > 0) svc._fallbackAudioSinks = svc.audioInfoProc.sinkBuf;
            if (svc.audioInfoProc.sourceBuf.length > 0) svc._fallbackAudioSources = svc.audioInfoProc.sourceBuf;
            const sMap = {};
            const sList = svc.audioInfoProc.sinkBuf.length > 0 ? svc.audioInfoProc.sinkBuf : svc.audioSinks;
            for (let i = 0; i < sList.length; i++) {
                sMap[sList[i].index] = sList[i].description;
            }
            const enrichedStreams = [];
            for (let j = 0; j < svc.audioInfoProc.streamBuf.length; j++) {
                const st = Object.assign({}, svc.audioInfoProc.streamBuf[j]);
                st.sinkDesc = sMap[st.sinkIndex] || svc.audioSinkName;
                enrichedStreams.push(st);
            }
            svc._fallbackAudioAppStreams = enrichedStreams;
        }
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (s.indexOf("DEFS|") === 0) {
                    const p = s.split("|");
                    if (p[1]) svc._fallbackDefaultSinkName = p[1];
                    if (p[2]) svc._fallbackDefaultSourceName = p[2];
                } else if (s.indexOf("SINK|") === 0) {
                    const p = s.split("|");
                    const idx = parseInt(p[1]) || 0;
                    const name = p[2] || "";
                    const desc = p[3] || name;
                    const mute = p[4] === "true";
                    const vol = parseInt(p[5]) || 0;
                    const isBt = name.indexOf("bluez") !== -1 || desc.toLowerCase().indexOf("buds") !== -1;
                    svc.audioInfoProc.sinkBuf.push({
                        index: idx,
                        name: name,
                        description: desc,
                        icon: isBt ? "headphones" : "volume",
                        transport: isBt ? "Bluetooth Audio · 48 kHz" : "ALSA HiFi Estéreo · 48 kHz",
                        vol: vol,
                        volume: vol,
                        mute: mute,
                        isDefault: (name === svc.defaultSinkIdName)
                    });
                } else if (s.indexOf("SRC|") === 0) {
                    const p = s.split("|");
                    const idx = parseInt(p[1]) || 0;
                    const name = p[2] || "";
                    const desc = p[3] || name;
                    const mute = p[4] === "true";
                    const vol = parseInt(p[5]) || 0;
                    const isBt = name.indexOf("bluez") !== -1;
                    svc.audioInfoProc.sourceBuf.push({
                        index: idx,
                        name: name,
                        description: desc,
                        icon: isBt ? "headphones" : "mic",
                        transport: isBt ? "Bluetooth HFP/mSBC · 48 kHz" : (name.indexOf("Mic1") !== -1 ? "Matriz Digital Interna · 48 kHz" : "Entrada Analógica Estéreo · 48 kHz"),
                        vol: vol,
                        volume: vol,
                        mute: mute,
                        isDefault: (name === svc.defaultSourceIdName)
                    });
                } else if (s.indexOf("STRM|") === 0) {
                    const p = s.split("|");
                    const idx = parseInt(p[1]) || 0;
                    const app = p[2] || "Aplicación";
                    const media = p[3] || "Flujo de audio";
                    const mute = p[4] === "true";
                    const vol = parseInt(p[5]) || 100;
                    const sinkIdx = parseInt(p[6]) || 0;
                    svc.audioInfoProc.streamBuf.push({
                        index: idx,
                        app: app,
                        media: media,
                        mute: mute,
                        vol: vol,
                        sinkIndex: sinkIdx,
                        sinkDesc: ""
                    });
                }
            }
        }
    }

    // =========================================================================
    // 4. BATERÍA Y PERFIL DE RENDIMIENTO DEL DISPOSITIVO (`powerprofilesctl`)
    // =========================================================================
    property int sysBatteryPct: 100
    property string sysBatteryStatus: "Full"
    property string powerProfile: "power-saver" // "power-saver" | "balanced" | "performance"
    onPowerProfileChanged: { if (theme) theme.scheduleSaveConfig(); }

    readonly property bool batteryCharging: {
        const dev = UPower.displayDevice;
        if (dev && dev.ready) {
            if (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.PendingCharge) {
                return true;
            }
            if (dev.state === UPowerDeviceState.Discharging) {
                return false;
            }
        }
        if (UPower.onBattery !== undefined && !UPower.onBattery) {
            return true;
        }
        const st = (sysBatteryStatus || "").toLowerCase();
        return st === "charging";
    }

    readonly property int batteryBars: {
        if (batteryPct >= 70) return 3;
        if (batteryPct >= 37) return 2;
        if (batteryPct >= 10) return 1;
        return 0;
    }

    readonly property string batteryIconName: batteryCharging ? "battery-charging" : ("battery-" + batteryBars)

    readonly property string batteryStatus: {
        const dev = UPower.displayDevice;
        if (dev && dev.ready) {
            if (dev.state === UPowerDeviceState.Charging) return "Cargando";
            if (dev.state === UPowerDeviceState.PendingCharge) return "Conectado (CA)";
            if (dev.state === UPowerDeviceState.FullyCharged) return "Carga completa";
            if (dev.state === UPowerDeviceState.Discharging) return "En batería";
        }
        const st = (sysBatteryStatus || "").toLowerCase();
        if (st === "charging") return "Cargando";
        if (st === "full") return "Carga completa";
        if (st === "not charging") return "Conectado (CA)";
        if (st === "discharging") return "En batería";
        return sysBatteryStatus;
    }

    readonly property int batteryPct: {
        const dev = UPower.displayDevice;
        if (dev && dev.ready && dev.isPresent && dev.percentage > 0) {
            const p = dev.percentage <= 1.0 ? (dev.percentage * 100.0) : dev.percentage;
            return Math.round(p);
        }
        return sysBatteryPct;
    }

    readonly property string powerProfileLabel: {
        if (powerProfile === "performance") return "Rendimiento";
        if (powerProfile === "balanced") return "Equilibrado";
        return "Ahorro de energía";
    }

    function setPowerProfile(prof) {
        powerProfile = prof;
        Quickshell.execDetached(["powerprofilesctl", "set", prof]);
    }

    property var powerProfileProc: Process {
        command: ["powerprofilesctl", "get"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                const p = data.trim();
                if ((p === "power-saver" || p === "balanced" || p === "performance") && svc.theme) {
                    svc.theme.withConfigGuard(() => { svc.powerProfile = p; });
                }
            }
        }
    }

    // =========================================================================
    // 8. TELEMETRÍA DE HARDWARE BAJO DEMANDA (`nimbo doctor --json`)
    // =========================================================================
    property string distroName: "CachyOS"
    property string kernelVersion: "7.2.10-1-cachyos"
    property string cpuModel: "AMD Ryzen 5 8645HS w/ Radeon 760M"
    property int cpuThreads: 12
    property string userHost: (Quickshell.env("USER") || "user") + "@linux"

    property int cpuUsage: 7
    property int gpuUsage: 0
    property string dgpuName: "NVIDIA GeForce RTX 4050 Laptop GPU"
    property string dgpuState: "Activa"
    property int dgpuUsage: 0
    property real dgpuTempC: 37.0
    property int dgpuVramUsedMib: 15
    property int dgpuVramTotalMib: 6141
    property string dgpuVramText: "15 MiB / 6,0 GB"
    property real dgpuWatts: 1.9
    property int memUsagePct: 17
    property string memUsageText: "10,5 GB / 60,5 GB"
    property real cpuTempC: 42.0
    property real gpuTempC: 35.0
    property real nvmeTempC: 39.8
    property real ramTempC: 41.0
    property real boardTempC: 35.0
    property real apuWatts: 8.4
    property int fan1Rpm: 0
    property int fan2Rpm: 0
    property string nbfcConfigName: "Linux Workstation"
    property bool nbfcAuto: false
    property bool nbfcFan1Auto: false
    property bool nbfcFan2Auto: false
    property int nbfcFan1SpeedPct: 0
    property int nbfcFan1TargetPct: 0
    property int nbfcFan2SpeedPct: 0
    property int nbfcFan2TargetPct: 0
    property int nbfcManualSliderPct: 50
    property string batRequestedTab: ""

    property var nbfcRefreshTimer: Timer {
        interval: 380
        repeat: false
        onTriggered: svc.nbfcStatusProc.running = true
    }

    property var nbfcApplyProc: Process {
        running: false
        onExited: (exitCode, exitStatus) => {
            svc.nbfcRefreshTimer.restart();
            if (exitCode !== 0) {
                Quickshell.execDetached([
                    "sh", "-c",
                    "notify-send -u normal -a 'Nimbo Shell' 'Control de Ventiladores' 'No se pudo aplicar el perfil NBFC (sudo -n sin permisos o servicio nbfc inactivo).' 2>/dev/null || true"
                ]);
            }
        }
    }

    property var nbfcStatusProc: Process {
        command: [
            "sh", "-c",
            "LC_ALL=C nbfc status 2>/dev/null | awk -F: '" +
            "/Selected Config Name/{gsub(/^[ \\t]+|[ \\t]+$/,\"\",$2);cfg=$2}" +
            "/Fan Display Name/{idx++}" +
            "/Auto Control Enabled/{gsub(/^[ \\t]+|[ \\t]+$/,\"\",$2);auto[idx]=(tolower($2)==\"true\"?1:0)}" +
            "/Current Fan Speed/{gsub(/^[ \\t]+|[ \\t]+$/,\"\",$2);spd[idx]=$2+0}" +
            "/Target Fan Speed/{gsub(/^[ \\t]+|[ \\t]+$/,\"\",$2);tgt[idx]=$2+0}" +
            "END{if(idx>0) printf \"{\\\"cfg\\\":\\\"%s\\\",\\\"f1_auto\\\":%d,\\\"f1_spd\\\":%.0f,\\\"f1_tgt\\\":%.0f,\\\"f2_auto\\\":%d,\\\"f2_spd\\\":%.0f,\\\"f2_tgt\\\":%.0f}\\n\",cfg,auto[1]+0,spd[1]+0,tgt[1]+0,auto[2]+0,spd[2]+0,tgt[2]+0}'"
        ]
        running: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.cfg) svc.nbfcConfigName = obj.cfg;
                    svc.nbfcFan1Auto = (obj.f1_auto === 1);
                    svc.nbfcFan2Auto = (obj.f2_auto === 1);
                    svc.nbfcAuto = svc.nbfcFan1Auto && svc.nbfcFan2Auto;
                    if (obj.f1_spd !== undefined) svc.nbfcFan1SpeedPct = Math.max(0, Math.min(100, Math.round(obj.f1_spd)));
                    if (obj.f1_tgt !== undefined) svc.nbfcFan1TargetPct = Math.max(0, Math.min(100, Math.round(obj.f1_tgt)));
                    if (obj.f2_spd !== undefined) svc.nbfcFan2SpeedPct = Math.max(0, Math.min(100, Math.round(obj.f2_spd)));
                    if (obj.f2_tgt !== undefined) svc.nbfcFan2TargetPct = Math.max(0, Math.min(100, Math.round(obj.f2_tgt)));
                    if (!svc.nbfcAuto) {
                        svc.nbfcManualSliderPct = svc.nbfcFan1TargetPct;
                    }
                } catch (e) {}
            }
        }
    }

    function setNbfcFanAuto() {
        nbfcAuto = true;
        nbfcFan1Auto = true;
        nbfcFan2Auto = true;
        nbfcApplyProc.running = false;
        nbfcApplyProc.command = ["sh", "-c", "nbfc set -a 2>/dev/null || sudo -n nbfc set -a 2>/dev/null"];
        nbfcApplyProc.running = true;
    }

    function setNbfcFanSpeed(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        nbfcAuto = false;
        nbfcFan1Auto = false;
        nbfcFan2Auto = false;
        nbfcFan1TargetPct = clamped;
        nbfcFan2TargetPct = clamped;
        nbfcManualSliderPct = clamped;
        nbfcApplyProc.running = false;
        nbfcApplyProc.command = [
            "sh", "-c",
            "nbfc set -s \"$1\" 2>/dev/null || sudo -n nbfc set -s \"$1\" 2>/dev/null",
            "sh",
            String(clamped)
        ];
        nbfcApplyProc.running = true;
    }

    function setNbfcSingleFanSpeed(fanIdx, pct) {
        const idx = fanIdx === 1 ? 1 : 0;
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        if (idx === 0) {
            nbfcFan1Auto = false;
            nbfcFan1TargetPct = clamped;
        } else {
            nbfcFan2Auto = false;
            nbfcFan2TargetPct = clamped;
        }
        nbfcAuto = nbfcFan1Auto && nbfcFan2Auto;
        nbfcApplyProc.running = false;
        nbfcApplyProc.command = [
            "sh", "-c",
            "nbfc set -f \"$1\" -s \"$2\" 2>/dev/null || sudo -n nbfc set -f \"$1\" -s \"$2\" 2>/dev/null",
            "sh",
            String(idx),
            String(clamped)
        ];
        nbfcApplyProc.running = true;
    }

    function toggleFansOverlay() {
        if (!theme) return;
        if (theme.activeOverlay === "sub_battery" && batRequestedTab === "turbinas") {
            theme.activeOverlay = "none";
        } else {
            batRequestedTab = "turbinas";
            theme.activeOverlay = "sub_battery";
            nbfcStatusProc.running = true;
        }
    }
    property string netRxText: "0,0 KiB/s"
    property string netTxText: "0,0 KiB/s"
    property int brightnessPct: 100
    onBrightnessPctChanged: {
        if (!theme) return;
        if (!theme.osdBootSettled || theme._loadingConfig) {
            theme._lastOsdBrightnessPct = brightnessPct;
            return;
        }
        if (brightnessPct !== theme._lastOsdBrightnessPct) {
            theme._lastOsdBrightnessPct = brightnessPct;
            if (theme.activeOverlay !== "control") {
                theme.triggerOsd("brightness", "sun", "Brillo", "Pantalla principal", brightnessPct, 100, true, false, "");
            }
        }
    }
    property var desktopProcesses: []
    property real totalShellRssMib: 0.0

    property var brightnessSyncProc: Process {
        command: [
            "sh", "-c",
            "brightnessctl -m 2>/dev/null | awk -F, '{gsub(/%/,\"\",$4); if($4!=\"\") print $4}' | head -n 1"
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                const val = parseInt(line.trim(), 10);
                if (!isNaN(val) && val >= 0 && val <= 100) {
                    svc.brightnessPct = Math.max(1, val);
                }
            }
        }
    }

    // Vigilante udev de retroiluminación (0% CPU en reposo): detecta teclas/apps externas de brillo
    property var backlightUdevProc: Process {
        command: ["sh", "-c", "exec udevadm monitor --udev --subsystem-match=backlight 2>/dev/null"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line && line.indexOf("UDEV") !== -1) {
                    svc.brightnessSyncProc.running = false;
                    svc.brightnessSyncProc.running = true;
                }
            }
        }
    }

    function setBrightnessPct(pct) {
        const clamped = Math.max(5, Math.min(100, Math.round(pct)));
        brightnessPct = clamped;
        Quickshell.execDetached(["brightnessctl", "set", clamped + "%"]);
    }

    property var telemetryProc: Process {
        command: ["sh", "-c", "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo doctor --json"]
        running: false

        stdout: SplitParser {
            onRead: data => {
                try {
                    const obj = JSON.parse(data);
                    if (obj.distro) svc.distroName = obj.distro;
                    if (obj.kernel) svc.kernelVersion = obj.kernel;
                    if (obj.cpu_model) svc.cpuModel = obj.cpu_model;
                    if (obj.cpu_threads) svc.cpuThreads = obj.cpu_threads;
                    if (obj.user_host) svc.userHost = obj.user_host;
                    if (obj.cpu_usage_pct !== undefined) svc.cpuUsage = obj.cpu_usage_pct;
                    if (obj.gpu_usage_pct !== undefined) svc.gpuUsage = obj.gpu_usage_pct;
                    if (obj.dgpu_name) svc.dgpuName = obj.dgpu_name;
                    if (obj.dgpu_power_state) svc.dgpuState = obj.dgpu_power_state;
                    if (obj.dgpu_usage_pct !== undefined) svc.dgpuUsage = obj.dgpu_usage_pct;
                    if (obj.dgpu_temp_c !== null && obj.dgpu_temp_c !== undefined) svc.dgpuTempC = obj.dgpu_temp_c;
                    if (obj.dgpu_power_watts !== null && obj.dgpu_power_watts !== undefined) svc.dgpuWatts = obj.dgpu_power_watts;
                    if (obj.dgpu_vram_used_mib !== undefined && obj.dgpu_vram_total_mib !== undefined) {
                        svc.dgpuVramUsedMib = obj.dgpu_vram_used_mib;
                        svc.dgpuVramTotalMib = obj.dgpu_vram_total_mib;
                        svc.dgpuVramText = obj.dgpu_vram_used_mib + " MiB / " + (obj.dgpu_vram_total_mib / 1024.0).toFixed(1).replace(".", ",") + " GB";
                    }
                    if (obj.cpu_temp_c !== null && obj.cpu_temp_c !== undefined) svc.cpuTempC = obj.cpu_temp_c;
                    if (obj.gpu_temp_c !== null && obj.gpu_temp_c !== undefined) svc.gpuTempC = obj.gpu_temp_c;
                    if (obj.nvme_temp_c !== null && obj.nvme_temp_c !== undefined) svc.nvmeTempC = obj.nvme_temp_c;
                    if (obj.ram_temp_c !== null && obj.ram_temp_c !== undefined) svc.ramTempC = obj.ram_temp_c;
                    if (obj.board_temp_c !== null && obj.board_temp_c !== undefined) svc.boardTempC = obj.board_temp_c;
                    if (obj.package_power_watts !== null && obj.package_power_watts !== undefined) svc.apuWatts = obj.package_power_watts;
                    if (obj.battery_pct !== null && obj.battery_pct !== undefined) svc.sysBatteryPct = obj.battery_pct;
                    if (obj.battery_status) svc.sysBatteryStatus = obj.battery_status;
                    if (obj.brightness_pct !== null && obj.brightness_pct !== undefined) svc.brightnessPct = obj.brightness_pct;
                    if (obj.net_rx_kibs !== undefined) {
                        if (svc.theme) svc.theme.netRxKibs = obj.net_rx_kibs;
                        svc.netRxText = obj.net_rx_kibs.toFixed(1).replace(".", ",") + " KiB/s";
                        if (svc.theme) {
                            const nextRx = svc.theme.netRxHistory.slice(1);
                            nextRx.push(obj.net_rx_kibs);
                            svc.theme.netRxHistory = nextRx;
                            if (obj.net_rx_kibs > svc.theme.netPeakKibs) svc.theme.netPeakKibs = obj.net_rx_kibs;
                        }
                    }
                    if (obj.net_tx_kibs !== undefined) {
                        if (svc.theme) svc.theme.netTxKibs = obj.net_tx_kibs;
                        svc.netTxText = obj.net_tx_kibs.toFixed(1).replace(".", ",") + " KiB/s";
                        if (svc.theme) {
                            const nextTx = svc.theme.netTxHistory.slice(1);
                            nextTx.push(obj.net_tx_kibs);
                            svc.theme.netTxHistory = nextTx;
                        }
                    }
                    if (obj.fans && obj.fans.length > 0) {
                        svc.fan1Rpm = obj.fans[0].rpm || 0;
                        if (obj.fans.length > 1) svc.fan2Rpm = obj.fans[1].rpm || 0;
                    }
                    if (obj.desktop_processes && Array.isArray(obj.desktop_processes)) {
                        svc.desktopProcesses = obj.desktop_processes;
                        let sumRss = 0.0;
                        for (let i = 0; i < obj.desktop_processes.length; i++) {
                            sumRss += (obj.desktop_processes[i].rss_mib || 0);
                        }
                        svc.totalShellRssMib = sumRss;
                    }
                    if (obj.mem_total_mib > 0) {
                        svc.memUsagePct = Math.round((obj.mem_used_mib / obj.mem_total_mib) * 100);
                        svc.memUsageText = (obj.mem_used_mib / 1024).toFixed(1).replace(".", ",") + " GB / " + (obj.mem_total_mib / 1024).toFixed(1).replace(".", ",") + " GB";
                    }
                } catch (e) {}
            }
        }
    }

    property var telemetryStartDelayTimer: Timer {
        interval: 320
        repeat: false
        onTriggered: {
            if (svc.telemetryTimer.running && !svc.telemetryProc.running) {
                svc.telemetryProc.running = true;
            }
        }
    }

    property var telemetryTimer: Timer {
        interval: 2000
        running: svc.theme ? (svc.theme.activeOverlay === "control" || svc.theme.activeOverlay === "performance" || svc.theme.activeOverlay === "sub_battery" || svc.theme.activeOverlay === "sub_wifi") : false
        repeat: true
        triggeredOnStart: false
        onRunningChanged: {
            if (running) svc.telemetryStartDelayTimer.restart();
            else svc.telemetryStartDelayTimer.stop();
        }
        onTriggered: {
            svc.telemetryProc.running = true;
            if (svc.theme && svc.theme.activeOverlay === "sub_battery") {
                svc.nbfcStatusProc.running = true;
            }
        }
    }

    // Luz nocturna, Cafeína, Inactividad Inteligente, Biometría y Bloqueo de Sesión
    property bool nightLightActive: false
    onNightLightActiveChanged: {
        if (theme && theme.osdBootSettled && !theme._loadingConfig) {
            theme.triggerOsd(
                "nightlight",
                "moon",
                nightLightActive ? "Luz nocturna activa" : "Luz nocturna desactivada",
                nightLightActive ? "Filtro cálido 4200K" : "Temperatura de color nativa",
                0,
                100,
                false,
                !nightLightActive,
                ""
            );
        }
    }
    property bool caffeineActive: false
    onCaffeineActiveChanged: {
        if (theme && theme.osdBootSettled && !theme._loadingConfig) {
            theme.triggerOsd(
                "caffeine",
                "zap",
                caffeineActive ? "Modo Cafeína activo" : "Modo Cafeína desactivado",
                caffeineActive ? "Suspensión e inactividad inhibidas" : "Ahorro de energía restaurado",
                0,
                100,
                false,
                !caffeineActive,
                ""
            );
        }
    }
    property bool sessionLocked: false
    property bool lockPreviewOpen: false
    property string lockPreviewMode: ""
    property int idleLockTimeoutSec: 300
    onIdleLockTimeoutSecChanged: { if (theme) theme.scheduleSaveConfig(); }
    property int idleLockAcTimeoutSec: 600
    onIdleLockAcTimeoutSecChanged: { if (theme) theme.scheduleSaveConfig(); }

    readonly property bool onBatteryPower: {
        if (UPower.onBattery !== undefined) return Boolean(UPower.onBattery);
        const dev = UPower.displayDevice;
        if (dev && dev.ready) return dev.state === UPowerDeviceState.Discharging;
        return String(sysBatteryStatus || "").toLowerCase() === "discharging";
    }

    readonly property int effectiveIdleLockTimeoutSec: onBatteryPower ? idleLockTimeoutSec : idleLockAcTimeoutSec
    property int idleDimLeadSec: 5
    property int _lastIdleDimLeadSec: 5
    property bool preLockDimPreviewActive: false
    onIdleDimLeadSecChanged: {
        if (idleDimLeadSec > 0) _lastIdleDimLeadSec = idleDimLeadSec;
        if (theme) theme.scheduleSaveConfig();
    }
    property Timer preLockDimPreviewTimer: Timer {
        interval: 5000
        repeat: false
        onTriggered: {
            svc.preLockDimPreviewActive = false;
        }
    }
    property bool idleSmartMedia: true
    onIdleSmartMediaChanged: { if (theme) theme.scheduleSaveConfig(); }

    function _isMusicOnlyAppKey(raw) {
        const k = String(raw || "").trim().toLowerCase();
        if (!k) return false;
        const musicTokens = [
            "spotify", "amberol", "elisa", "rhythmbox", "lollypop", "audacious",
            "cmus", "ncmpcpp", "mpd", "cantata", "strawberry", "clementine",
            "deadbeef", "pragha", "quodlibet", "g4music", "gapless", "musikcube",
            "feishin", "supersonic", "sonixd", "tauon", "cider", "tidal-hifi",
            "youtube-music", "youtubemusic", "pear-desktop", "soundcloud", "deezer",
            "qobuz", "spotube", "harmonoid", "nuclear", "museeks", "amarok", "fooyin"
        ];
        for (let i = 0; i < musicTokens.length; i++) {
            if (k.indexOf(musicTokens[i]) !== -1) return true;
        }
        return false;
    }

    function _isMusicOnlyUrl(rawUrl) {
        const u = String(rawUrl || "").trim().toLowerCase();
        if (!u) return false;
        return u.indexOf("music.youtube.com") !== -1
            || u.indexOf("open.spotify.com") !== -1
            || u.indexOf("soundcloud.com") !== -1
            || u.indexOf("music.apple.com") !== -1
            || u.indexOf("tidal.com") !== -1
            || u.indexOf("deezer.com") !== -1
            || u.indexOf("bandcamp.com") !== -1
            || u.indexOf("qobuz.com") !== -1
            || u.indexOf("pandora.com") !== -1
            || u.indexOf("tunein.com") !== -1;
    }

    function _isDedicatedVideoPlayerKey(raw) {
        const k = String(raw || "").trim().toLowerCase();
        if (!k) return false;
        const videoTokens = [
            "mpv", "vlc", "celluloid", "haruna", "smplayer", "totem", "showtime",
            "clapper", "dragon", "kodi", "stremio", "jellyfin", "plex", "freetube",
            "parabolic", "pipeline", "tubefeeder"
        ];
        for (let i = 0; i < videoTokens.length; i++) {
            if (k.indexOf(videoTokens[i]) !== -1) return true;
        }
        return false;
    }

    function _isVideoCallAppKey(raw) {
        const k = String(raw || "").trim().toLowerCase();
        if (!k) return false;
        const callTokens = [
            "vesktop", "discord", "equibop", "webcord", "armcord",
            "zoom", "teams", "jitsi", "slack", "element", "telegram"
        ];
        for (let i = 0; i < callTokens.length; i++) {
            if (k.indexOf(callTokens[i]) !== -1) return true;
        }
        return false;
    }

    function _toplevelTitle(ht) {
        if (!ht) return "";
        if (ht.wayland && ht.wayland.title) {
            const wt = String(ht.wayland.title).trim();
            if (wt.length > 0) return wt;
        }
        if (ht.title) {
            const t = String(ht.title).trim();
            if (t.length > 0) return t;
        }
        const ipc = ht.lastIpcObject;
        if (ipc && ipc.title) return String(ipc.title).trim();
        return "";
    }

    function _isToplevelVisibleNow(ht) {
        if (!theme || !theme.isMappedHyprToplevel(ht)) return false;
        const ipc = ht.lastIpcObject;
        if (ipc && ipc.hidden === true) return false;
        if (ipc && ipc.pinned === true) return true;
        return theme.isHyprToplevelOnActiveView(ht);
    }

    function _isPipToplevel(ht) {
        if (!ht) return false;
        const ipc = ht.lastIpcObject;
        if (ipc && Array.isArray(ipc.tags)) {
            for (let i = 0; i < ipc.tags.length; i++) {
                const tg = String(ipc.tags[i] || "").toLowerCase();
                if (tg === "pip" || tg === "+pip") return true;
            }
        }
        const t = _toplevelTitle(ht).toLowerCase();
        const initT = (ipc && (ipc.initialTitle || ipc.initial_title))
            ? String(ipc.initialTitle || ipc.initial_title).trim().toLowerCase()
            : "";
        return t === "picture-in-picture"
            || t === "picture in picture"
            || t === "imagen en imagen"
            || t === "imagen-en-imagen"
            || initT === "picture-in-picture"
            || initT === "picture in picture"
            || initT === "imagen en imagen"
            || initT === "imagen-en-imagen";
    }

    readonly property bool hasVisiblePipWindow: {
        const _seq = theme ? theme._rawWindowStateSeq : 0;
        const hList = theme ? (theme.hyprToplevels || []) : [];
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (_isToplevelVisibleNow(ht) && _isPipToplevel(ht)) return true;
        }
        return false;
    }

    readonly property bool hasVisibleNonMusicWindow: {
        const _seq = theme ? theme._rawWindowStateSeq : 0;
        const hList = theme ? (theme.hyprToplevels || []) : [];
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!_isToplevelVisibleNow(ht)) continue;
            const wName = (ht.workspace && ht.workspace.name) ? String(ht.workspace.name) : "";
            if (wName === "special:music") continue;
            const appKey = theme ? theme.toplevelAppKey(ht) : "";
            if (_isMusicOnlyAppKey(appKey)) continue;
            return true;
        }
        return false;
    }

    readonly property string activeMprisVideoReason: {
        const _seq = theme ? theme._rawWindowStateSeq : 0;
        const list = Mpris.players ? Mpris.players.values : [];
        if (!list || list.length === 0) return "";
        const hList = theme ? (theme.hyprToplevels || []) : [];

        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (!p || !p.isPlaying) continue;

            const ident = String(p.identity || "");
            const dEntry = String(p.desktopEntry || "");
            const dbus = String(p.dbusName || "");
            const combinedApp = (ident + " " + dEntry + " " + dbus).toLowerCase();

            // 1. Excluir reproductores dedicados de música
            if (_isMusicOnlyAppKey(combinedApp)) continue;

            // 2. Excluir URLs de plataformas de solo música (YouTube Music, Spotify Web, SoundCloud, etc.)
            const meta = p.metadata || ({});
            const rawUrl = String(meta["xesam:url"] || "").trim();
            if (_isMusicOnlyUrl(rawUrl)) continue;

            const label = String(ident || dEntry || "Vídeo").trim();

            // 3. Si hay una ventana Picture-in-Picture visible en pantalla, el usuario está viendo el vídeo
            if (hasVisiblePipWindow) {
                return "Picture-in-Picture · " + label;
            }

            // 4. Reproductor de vídeo dedicado (mpv, vlc, stremio, etc.): exigir que su ventana sea visible en el workspace actual
            if (_isDedicatedVideoPlayerKey(combinedApp)) {
                for (let j = 0; j < hList.length; j++) {
                    const ht = hList[j];
                    if (!_isToplevelVisibleNow(ht)) continue;
                    const winApp = (theme ? theme.toplevelAppKey(ht) : "").toLowerCase();
                    if (_isDedicatedVideoPlayerKey(winApp) || combinedApp.indexOf(winApp) !== -1) {
                        return "Vídeo · " + label;
                    }
                }
                continue;
            }

            // 5. Navegador web: exigir que la pestaña del vídeo sea la pestaña activa visible en una ventana del workspace actual
            const rawTrack = String(p.trackTitle || meta["xesam:title"] || "").trim().toLowerCase();
            const prefixTrack = rawTrack.length >= 14 ? rawTrack.substring(0, 18).trim() : rawTrack;
            const urlLow = rawUrl.toLowerCase();
            const isKnownVideoSite = urlLow.indexOf("youtube.com/watch") !== -1
                || urlLow.indexOf("youtube.com/shorts") !== -1
                || urlLow.indexOf("youtube.com/live") !== -1
                || urlLow.indexOf("youtu.be/") !== -1
                || urlLow.indexOf("twitch.tv") !== -1
                || urlLow.indexOf("netflix.com") !== -1
                || urlLow.indexOf("disneyplus.com") !== -1
                || urlLow.indexOf("primevideo.com") !== -1
                || urlLow.indexOf("crunchyroll.com") !== -1
                || urlLow.indexOf("vimeo.com") !== -1;

            for (let k = 0; k < hList.length; k++) {
                const ht2 = hList[k];
                if (!_isToplevelVisibleNow(ht2)) continue;
                const wName = (ht2.workspace && ht2.workspace.name) ? String(ht2.workspace.name) : "";
                if (wName === "special:music") continue;
                const winTitle = _toplevelTitle(ht2).toLowerCase();
                if (!winTitle) continue;

                if (rawTrack.length >= 3 && (winTitle.indexOf(rawTrack) !== -1 || (prefixTrack.length >= 8 && winTitle.indexOf(prefixTrack) !== -1))) {
                    return "Vídeo visible · " + label;
                }
                if (rawTrack.length < 3 && isKnownVideoSite) {
                    if (winTitle.indexOf("youtube") !== -1 || winTitle.indexOf("twitch") !== -1 || winTitle.indexOf("netflix") !== -1 || winTitle.indexOf("disney") !== -1 || winTitle.indexOf("prime video") !== -1 || winTitle.indexOf("crunchyroll") !== -1 || winTitle.indexOf("vimeo") !== -1) {
                        return "Vídeo web · " + label;
                    }
                }
            }
        }
        return "";
    }

    readonly property string activePipewireMediaApp: {
        if (!Pipewire.ready || audioMuted) return "";
        const lgs = (Pipewire.linkGroups && Pipewire.linkGroups.values) ? Pipewire.linkGroups.values : [];
        for (let i = 0; i < lgs.length; i++) {
            const lg = lgs[i];
            if (!lg || lg.state !== PwLinkState.Active) continue;
            const src = lg.source;
            const tgt = lg.target;
            if (!src || !tgt) continue;
            if (!src.isStream || tgt.isStream || !tgt.isSink) continue;
            const rawLabel = String(src.description || src.nickname || src.name || "").trim();
            const low = (String(src.name || "") + " " + String(src.description || "") + " " + String(src.nickname || "")).toLowerCase();
            if (low.trim().length === 0) continue;
            if (_isMusicOnlyAppKey(low)) continue;
            if (low.indexOf("waywallen") !== -1
                || low.indexOf("quickshell") !== -1
                || low.indexOf("nimbo") !== -1
                || low.indexOf("cava") !== -1
                || low.indexOf("easyeffects") !== -1
                || low.indexOf("jamesdsp") !== -1
                || low.indexOf("loopback") !== -1
                || low.indexOf("speech-dispatcher") !== -1
                || low.indexOf("libcanberra") !== -1
                || low.indexOf("pw-play") !== -1
                || low.indexOf("paplay") !== -1
                || low.indexOf("bell") !== -1) {
                continue;
            }
            return rawLabel.length > 0 ? rawLabel : "Multimedia";
        }
        return "";
    }

    property bool pipewireMediaSustained: false
    property bool vcnGpuDecoding: false

    property var vcnProbeProc: Process {
        property string _out: ""
        command: [
            "sh", "-c",
            "for f in /sys/class/drm/card*/device/vcn_busy_percent; do " +
            "if [ -r \"$f\" ] && read -r v < \"$f\"; then " +
            "case \"$v\" in ''|0) ;; *) printf '1\\n'; exit 0 ;; esac; " +
            "fi; done; printf '0\\n'"
        ]
        running: false
        onStarted: { _out = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.vcnProbeProc._out += chunk; }
        }
        onExited: code => {
            const clean = svc.vcnProbeProc._out.trim();
            svc.vcnProbeProc._out = "";
            svc.vcnGpuDecoding = (code === 0 && clean === "1");
        }
    }

    function _probeVcnOnce() {
        if (!idleSmartMedia || sessionLocked || activePipewireMediaApp.length === 0) {
            vcnGpuDecoding = false;
            return;
        }
        if (!vcnProbeProc.running) {
            vcnProbeProc.running = true;
        }
    }

    property Timer pipewireSustainedTimer: Timer {
        interval: 3500
        repeat: false
        onTriggered: {
            if (svc.activePipewireMediaApp.length > 0) {
                svc.pipewireMediaSustained = true;
                svc._probeVcnOnce();
                if (svc.idleSmartMedia && !svc.sessionLocked && svc.activeMprisVideoReason.length === 0) {
                    svc.vcnRecheckTimer.restart();
                }
            }
        }
    }

    property Timer vcnRecheckTimer: Timer {
        interval: 12000
        repeat: true
        running: false
        onTriggered: {
            if (!svc.idleSmartMedia || svc.sessionLocked || svc.activePipewireMediaApp.length === 0 || svc.activeMprisVideoReason.length > 0) {
                stop();
                if (svc.activePipewireMediaApp.length === 0) svc.vcnGpuDecoding = false;
                return;
            }
            svc._probeVcnOnce();
        }
    }

    onActivePipewireMediaAppChanged: {
        if (activePipewireMediaApp.length > 0) {
            if (!pipewireMediaSustained && !pipewireSustainedTimer.running) {
                pipewireSustainedTimer.restart();
            } else if (pipewireMediaSustained) {
                _probeVcnOnce();
            }
        } else {
            pipewireSustainedTimer.stop();
            vcnRecheckTimer.stop();
            pipewireMediaSustained = false;
            vcnGpuDecoding = false;
        }
    }

    readonly property string activePipewireVideoReason: {
        const _seq = theme ? theme._rawWindowStateSeq : 0;
        if (!pipewireMediaSustained || activePipewireMediaApp.length === 0) return "";
        const appLabel = activePipewireMediaApp.trim();

        // 1. Ventana PiP visible con flujo de audio activo (vídeo web sin MPRIS en PiP)
        if (hasVisiblePipWindow) {
            return "Picture-in-Picture · " + appLabel;
        }

        // 2. Decodificador hardware de vídeo GPU activo (AMD VCN > 0%) con ventana no musical visible
        if (vcnGpuDecoding && hasVisibleNonMusicWindow) {
            return "Vídeo GPU · " + appLabel;
        }

        // 3. Videollamada o reproductor de vídeo dedicado visible en el workspace actual
        const hList = theme ? (theme.hyprToplevels || []) : [];
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!_isToplevelVisibleNow(ht)) continue;
            const winKey = (theme ? theme.toplevelAppKey(ht) : "").toLowerCase();
            if (_isDedicatedVideoPlayerKey(winKey) && _isDedicatedVideoPlayerKey(appLabel)) {
                return "Vídeo · " + appLabel;
            }
            if (_isVideoCallAppKey(winKey) && (_isVideoCallAppKey(appLabel) || appLabel.toLowerCase().indexOf("webrtc") !== -1 || appLabel.toLowerCase().indexOf("chromium") !== -1)) {
                return "Llamada/Stream · " + (theme ? theme.toplevelAppKey(ht) : winKey);
            }
        }
        return "";
    }

    readonly property string smartIdleActiveReason: {
        if (!idleSmartMedia || sessionLocked) return "";
        if (theme && theme.activeWindowFullscreen) return "Pantalla completa";
        if (activeMprisVideoReason.length > 0) return activeMprisVideoReason;
        if (activePipewireVideoReason.length > 0) return activePipewireVideoReason;
        return "";
    }

    readonly property bool smartIdleInhibited: smartIdleActiveReason.length > 0
    property bool biometricFprintEnabled: false
    property bool biometricHowdyEnabled: false
    property bool fprintHardwareAvailable: false
    property bool howdyHardwareAvailable: false
    property bool fprintCliInstalled: false
    property bool howdyCliInstalled: false
    property bool biometricFprintPkgInstalled: false
    property bool biometricHowdyPkgInstalled: false
    property bool fprintPamModuleInstalled: false
    property bool howdyPamModuleInstalled: false
    property bool fprintPamReady: false
    property bool howdyPamReady: false
    property int fprintEnrolledCount: 0
    property int howdyEnrolledCount: 0
    property string fprintHardwareLabel: ""
    property string howdyHardwareLabel: ""
    property string fprintInstallMethod: ""
    property string howdyInstallMethod: ""
    property string biometricDistroFamily: ""
    property string biometricAurHelper: ""
    property bool biometricFprintBusy: false
    property bool biometricHowdyBusy: false
    property string biometricActionNote: ""
    property bool biometricActionIsError: false
    onBiometricFprintEnabledChanged: { if (theme) theme.scheduleSaveConfig(); }
    onBiometricHowdyEnabledChanged: { if (theme) theme.scheduleSaveConfig(); }

    function _applyBiometricKindFields(normKind, src, syncConfFlag) {
        if (!src || typeof src !== "object") return;
        const map = (normKind === "fprint") ? {
            pkg: "biometricFprintPkgInstalled",
            cli: "fprintCliInstalled",
            pam: "fprintPamModuleInstalled",
            hw: "fprintHardwareAvailable",
            hwLabel: "fprintHardwareLabel",
            enrolledCount: "fprintEnrolledCount",
            method: "fprintInstallMethod",
            ready: "fprintPamReady",
            conf: "biometricFprintEnabled"
        } : {
            pkg: "biometricHowdyPkgInstalled",
            cli: "howdyCliInstalled",
            pam: "howdyPamModuleInstalled",
            hw: "howdyHardwareAvailable",
            hwLabel: "howdyHardwareLabel",
            enrolledCount: "howdyEnrolledCount",
            method: "howdyInstallMethod",
            ready: "howdyPamReady",
            conf: "biometricHowdyEnabled"
        };

        if (typeof src.pkg_installed === "boolean") svc[map.pkg] = src.pkg_installed;
        if (typeof src.cli_installed === "boolean") svc[map.cli] = src.cli_installed;
        if (typeof src.pam_module_installed === "boolean") svc[map.pam] = src.pam_module_installed;
        if (typeof src.hardware_available === "boolean") svc[map.hw] = src.hardware_available;
        if (src.hardware_label !== undefined) {
            svc[map.hwLabel] = src.hardware_label ? String(src.hardware_label) : "";
        }
        if (typeof src.enrolled_count === "number" && !isNaN(src.enrolled_count)) {
            svc[map.enrolledCount] = Math.max(0, Math.floor(src.enrolled_count));
        }
        if (typeof src.install_method === "string") {
            svc[map.method] = src.install_method;
        }
        if (typeof src.ready === "boolean") {
            svc[map.ready] = Boolean(src.ready) && Boolean(svc[map.pam]);
        }
        if (syncConfFlag && typeof src.enabled_in_conf === "boolean") {
            if (theme) {
                theme.withConfigGuard(() => {
                    svc[map.conf] = Boolean(src.enabled_in_conf);
                });
            } else {
                svc[map.conf] = Boolean(src.enabled_in_conf);
            }
        }
    }

    property var biometricProbeProc: Process {
        property string _buf: ""
        property bool _queued: false
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; " +
            "exec nimbo biometric status --json"
        ]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.biometricProbeProc._buf += chunk; }
        }
        onExited: code => {
            const raw = svc.biometricProbeProc._buf.trim();
            svc.biometricProbeProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const obj = JSON.parse(raw);
                    if (obj && typeof obj === "object") {
                        svc.biometricDistroFamily = String(obj.distro_family || "");
                        svc.biometricAurHelper = obj.aur_helper ? String(obj.aur_helper) : "";
                        svc._applyBiometricKindFields("fprint", obj.fprint, false);
                        svc._applyBiometricKindFields("howdy", obj.howdy, false);
                    }
                } catch (e) {}
            }
            if (svc.biometricProbeProc._queued) {
                svc.biometricProbeProc._queued = false;
                Qt.callLater(svc.refreshBiometricCapabilities);
            }
        }
    }

    function refreshBiometricCapabilities() {
        if (biometricProbeProc.running) {
            biometricProbeProc._queued = true;
            return;
        }
        biometricProbeProc._queued = false;
        biometricProbeProc.running = true;
    }

    property var biometricActionProc: Process {
        property string _buf: ""
        property string _activeKind: ""
        property string _activeAction: ""
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.biometricActionProc._buf += chunk; }
        }
        onExited: code => {
            const raw = svc.biometricActionProc._buf.trim();
            const fallbackKind = svc.biometricActionProc._activeKind;
            const actionKind = svc.biometricActionProc._activeAction;
            svc.biometricActionProc._buf = "";
            svc.biometricActionProc._activeKind = "";
            svc.biometricActionProc._activeAction = "";

            svc.biometricFprintBusy = false;
            svc.biometricHowdyBusy = false;

            let handledJson = false;
            if (raw.length > 0) {
                try {
                    const obj = JSON.parse(raw);
                    if (obj && typeof obj === "object") {
                        handledJson = true;
                        const normKind = (obj.kind === "fprint" || obj.kind === "howdy")
                            ? obj.kind
                            : fallbackKind;
                        if (normKind === "fprint" || normKind === "howdy") {
                            svc._applyBiometricKindFields(normKind, obj, true);
                        }
                        const isErr = (!obj.ok || Boolean(obj.error) || code !== 0);
                        svc.biometricActionIsError = isErr;
                        svc.biometricActionNote = obj.message
                            ? String(obj.message)
                            : (isErr
                                ? "Error ejecutando operación biométrica."
                                : "Operación biométrica completada.");
                    }
                } catch (e) {}
            }

            if (!handledJson) {
                const isErr = (code !== 0);
                svc.biometricActionIsError = isErr;
                svc.biometricActionNote = raw.length > 0
                    ? raw
                    : (isErr
                        ? ("Error al ejecutar nimbo biometric " + (actionKind || "") + " (código " + code + ").")
                        : "Operación biométrica completada.");
            }

            svc.refreshBiometricCapabilities();
        }
    }

    function _startBiometricCommand(normKind, action, nimboArgs, pendingNote) {
        if (normKind !== "fprint" && normKind !== "howdy") return false;
        if (biometricFprintBusy || biometricHowdyBusy || biometricActionProc.running) return false;

        const isFprint = (normKind === "fprint");
        biometricActionIsError = false;
        biometricFprintBusy = isFprint;
        biometricHowdyBusy = !isFprint;
        biometricActionNote = pendingNote;

        biometricActionProc._activeKind = normKind;
        biometricActionProc._activeAction = action;
        biometricActionProc._buf = "";
        biometricActionProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; exec nimbo \"$@\"",
            "sh"
        ].concat(nimboArgs);
        biometricActionProc.running = true;
        return true;
    }

    function setBiometricEnabledWithPkg(kind, wantEnabled) {
        const normKind = String(kind || "").trim().toLowerCase();
        if (normKind !== "fprint" && normKind !== "howdy") return false;
        const isFprint = (normKind === "fprint");
        const want = Boolean(wantEnabled);
        const pkgInstalled = isFprint ? biometricFprintPkgInstalled : biometricHowdyPkgInstalled;
        const pkgLabel = isFprint ? "fprintd" : "Howdy";
        let note = "";
        if (want) {
            note = pkgInstalled
                ? ("Activando " + pkgLabel + "…")
                : ("Instalando " + pkgLabel + "…");
        } else {
            note = pkgInstalled
                ? ("Desinstalando " + pkgLabel + "…")
                : ("Desactivando " + pkgLabel + "…");
        }
        const sub = want ? "enable" : "disable";
        return _startBiometricCommand(
            normKind,
            sub,
            ["biometric", sub, normKind, "--no-reload", "--json"],
            note
        );
    }

    function enrollBiometric(kind) {
        const normKind = String(kind || "").trim().toLowerCase();
        if (normKind !== "fprint" && normKind !== "howdy") return false;
        const note = (normKind === "fprint")
            ? "Abriendo terminal para registrar huella (fprintd)…"
            : "Abriendo terminal para registrar rostro IR (Howdy)…";
        return _startBiometricCommand(
            normKind,
            "enroll",
            ["biometric", "enroll", normKind, "--json"],
            note
        );
    }

    property bool dpmsOffByIdle: false
    property double lastLockEpochMs: 0
    property string logindSessionPath: ""

    function formatIdleTimeoutLabel(sec) {
        const s = Math.round(Number(sec || 0));
        if (s <= 0) return "Nunca";
        if (s < 60) return s + " s";
        return Math.round(s / 60) + " min";
    }

    readonly property string idleLockTimeoutLabel: formatIdleTimeoutLabel(effectiveIdleLockTimeoutSec)

    readonly property string idleLockStatusText: {
        if (caffeineActive) return "Pausado por Modo Cafeína";
        const effSec = effectiveIdleLockTimeoutSec;
        const srcTag = onBatteryPower ? "Batería" : "CA";
        if (effSec <= 0) return "Desactivado en " + srcTag;
        if (smartIdleInhibited) return "En espera · " + smartIdleActiveReason;
        const dimLead = (idleDimLeadSec > 0 && effSec > 1)
            ? Math.min(idleDimLeadSec, effSec - 1)
            : 0;
        return dimLead > 0
            ? (srcTag + " · " + idleLockTimeoutLabel + " · dim -" + dimLead + "s")
            : (srcTag + " · bloquea tras " + idleLockTimeoutLabel);
    }

    function setIdleLockBatteryTimeout(sec) {
        const parsed = Math.round(Number(sec));
        const clamped = isNaN(parsed) ? 300 : Math.max(0, Math.min(7200, parsed));
        idleLockTimeoutSec = clamped;
    }

    function setIdleLockAcTimeout(sec) {
        const parsed = Math.round(Number(sec));
        const clamped = isNaN(parsed) ? 600 : Math.max(0, Math.min(7200, parsed));
        idleLockAcTimeoutSec = clamped;
    }

    function setIdleLockTimeout(sec) {
        if (onBatteryPower) {
            setIdleLockBatteryTimeout(sec);
        } else {
            setIdleLockAcTimeout(sec);
        }
    }

    function setIdleDimLeadSec(sec) {
        const parsed = Math.round(Number(sec));
        const clamped = isNaN(parsed) ? 5 : Math.max(0, Math.min(60, parsed));
        if (clamped > 0) _lastIdleDimLeadSec = clamped;
        idleDimLeadSec = clamped;
        if (clamped <= 0 && preLockDimPreviewActive) {
            stopPreLockDimPreview();
        }
    }

    function toggleIdleDimBeforeLock() {
        if (idleDimLeadSec > 0) {
            setIdleDimLeadSec(0);
        } else {
            setIdleDimLeadSec(_lastIdleDimLeadSec > 0 ? _lastIdleDimLeadSec : 5);
        }
    }

    function setIdleSmartMedia(enabled) {
        idleSmartMedia = Boolean(enabled);
    }

    function toggleIdleSmartMedia() {
        idleSmartMedia = !idleSmartMedia;
    }

    function stopPreLockDimPreview() {
        preLockDimPreviewTimer.stop();
        preLockDimPreviewActive = false;
    }

    function togglePreLockDimPreview() {
        if (preLockDimPreviewActive) {
            stopPreLockDimPreview();
            return;
        }
        if (sessionLocked) return;
        const previewSec = idleDimLeadSec > 0 ? idleDimLeadSec : (_lastIdleDimLeadSec > 0 ? _lastIdleDimLeadSec : 5);
        preLockDimPreviewTimer.interval = Math.max(1000, previewSec * 1000);
        preLockDimPreviewActive = true;
        preLockDimPreviewTimer.restart();
    }

    function setDpmsState(turnOn) {
        if (turnOn) {
            dpmsOffByIdle = false;
            Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.dpms('on'))"]);
        } else {
            dpmsOffByIdle = true;
            Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.dpms('off'))"]);
        }
    }

    onSessionLockedChanged: {
        if (sessionLocked) {
            stopPreLockDimPreview();
            lastLockEpochMs = Date.now();
            if (theme) theme.refreshKbLocks();
        } else if (dpmsOffByIdle) {
            setDpmsState(true);
        }
        if (theme) theme.waywallenAutoPauseTimer.restart();
    }

    property var logindSessionInitProc: Process {
        command: [
            "gdbus", "call", "--system",
            "--dest", "org.freedesktop.login1",
            "--object-path", "/org/freedesktop/login1",
            "--method", "org.freedesktop.login1.Manager.GetSession", "auto"
        ]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const m = String(line || "").match(/\/org\/freedesktop\/login1\/session\/[A-Za-z0-9_]+/);
                if (m && m[0]) {
                    svc.logindSessionPath = m[0];
                }
            }
        }
    }

    property var logindMonitorProc: Process {
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const s = String(line || "").trim();
                if (!s) return;
                const matchesOwnSession = !svc.logindSessionPath || s.indexOf(svc.logindSessionPath + ":") === 0;
                if (matchesOwnSession && s.indexOf("org.freedesktop.login1.Session.Lock") !== -1) {
                    if (!svc.sessionLocked) {
                        svc.lockSession();
                    }
                    return;
                }
                if (matchesOwnSession && s.indexOf("org.freedesktop.login1.Session.Unlock") !== -1) {
                    if (svc.sessionLocked) {
                        svc.unlockSession();
                    }
                    return;
                }
                if (s.indexOf("org.freedesktop.login1.Manager.PrepareForSleep") !== -1) {
                    if (s.indexOf("(true") !== -1) {
                        if (!svc.sessionLocked && !svc.caffeineActive) {
                            svc.lockSession();
                        }
                    } else if (s.indexOf("(false") !== -1) {
                        svc.setDpmsState(true);
                    }
                }
            }
        }
    }

    property var lockRestoreProc: Process {
        command: [
            "sh", "-c",
            "if [ -f \"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo.lock\" ]; then printf 'LOCKED\\n'; fi"
        ]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "LOCKED") {
                    if (svc.theme) {
                        if (svc.theme.screenshotStudioOpen) {
                            svc.theme.closeScreenshotStudio(false);
                        }
                        svc.theme.monitorAppOpen = false;
                        svc.theme.activeOverlay = "none";
                    }
                    svc.sessionLocked = true;
                }
            }
        }
    }

    function lockSession() {
        if (theme) {
            if (theme.screenshotStudioOpen) {
                theme.closeScreenshotStudio(false);
            }
            theme.monitorAppOpen = false;
            theme.activeOverlay = "none";
        }
        stopPreLockDimPreview();
        lockPreviewOpen = false;
        lockPreviewMode = "";
        lastLockEpochMs = Date.now();
        sessionLocked = true;
        Quickshell.execDetached([
            "sh", "-c",
            "umask 077 && RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\" && " +
            "TMP=\"$RDIR/.nimbo.lock.$$\" && printf 'locked\\n' > \"$TMP\" && chmod 0600 \"$TMP\" && mv -f \"$TMP\" \"$RDIR/nimbo.lock\"; " +
            "gdbus call --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1/session/auto --method org.freedesktop.login1.Session.SetLockedHint true >/dev/null 2>&1 || true"
        ]);
    }

    function unlockSession() {
        sessionLocked = false;
        Quickshell.execDetached([
            "sh", "-c",
            "rm -f \"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo.lock\"; " +
            "gdbus call --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1/session/auto --method org.freedesktop.login1.Session.SetLockedHint false >/dev/null 2>&1 || true"
        ]);
    }

    function toggleNightLight() {
        nightLightActive = !nightLightActive;
        if (nightLightActive) {
            Quickshell.execDetached([
                "sh", "-c",
                "if command -v hyprsunset >/dev/null 2>&1; then pkill -x hyprsunset 2>/dev/null; hyprsunset -t 4200 >/dev/null 2>&1 & " +
                "elif command -v wlsunset >/dev/null 2>&1; then pkill -x wlsunset 2>/dev/null; wlsunset -t 4200 -T 4201 >/dev/null 2>&1 & " +
                "elif command -v gammastep >/dev/null 2>&1; then pkill -x gammastep 2>/dev/null; gammastep -O 4200 >/dev/null 2>&1 & fi"
            ]);
        } else {
            Quickshell.execDetached(["sh", "-c", "pkill -x hyprsunset 2>/dev/null; pkill -x wlsunset 2>/dev/null; pkill -x gammastep 2>/dev/null || true"]);
        }
    }

    property var caffeineInhibitProc: Process {
        command: [
            "systemd-inhibit",
            "--what=idle:sleep",
            "--who=NimboCaffeine",
            "--why=Modo Cafeina activo en Nimbo",
            "tail", "-f", "/dev/null"
        ]
        running: svc.caffeineActive
    }

    function setCaffeine(active) {
        const next = Boolean(active);
        if (caffeineActive === next) return;
        caffeineActive = next;
        if (caffeineActive && dpmsOffByIdle) {
            setDpmsState(true);
        }
    }

    function toggleCaffeine() {
        setCaffeine(!caffeineActive);
    }
}
