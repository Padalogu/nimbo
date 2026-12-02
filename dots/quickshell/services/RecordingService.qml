import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // Estado de grabación de vídeo (gpu-screen-recorder + PipeWire)
    property bool isRecordingScreen: false
    property bool isRecordingPaused: false
    property bool isRecordingStarting: false
    property bool isRecordingStopping: false
    property int recordingElapsedSec: 0
    property int recordingCountdownRemaining: 0
    property bool recordingHudVisible: true
    property string recordingHudAnchor: "top" // "top" | "top-right" | "top-left" | "bottom"
    property string recordingOutputPath: ""
    property string lastRecordingPath: ""
    property int lastRecordingDurationSec: 0
    property bool recordingSavedBannerVisible: false
    property real recDeskVol: 1.0
    property bool recDeskMute: false
    property real recMicVol: 1.0
    property bool recMicMute: false
    property string recMicDevice: ""
    property bool recMicManualSelected: false
    property string recDefaultMicDesc: ""
    property bool recMicNoiseCancel: true
    property int recMicBoostDb: 12 // 0 | 6 | 12 | 18
    property bool recHideHudOnRecord: false
    property var recMicSources: []

    function _micVolumeInt(vol, boostDb) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(vol) || 0));
        const db = Math.max(0, Math.min(18, Number(boostDb) || 0));
        const factor = Math.pow(10.0, db / 60.0);
        return Math.round(clamped * factor * 65536);
    }

    function toggleRecordingNoiseCancel() {
        recMicNoiseCancel = !recMicNoiseCancel;
    }

    function cycleRecordingMicBoost() {
        if (recMicBoostDb < 6) recMicBoostDb = 6;
        else if (recMicBoostDb < 12) recMicBoostDb = 12;
        else if (recMicBoostDb < 18) recMicBoostDb = 18;
        else recMicBoostDb = 0;
        if (isRecordingScreen) {
            _applyLiveRecordingAudio("mic", recMicVol, recMicMute);
        }
    }

    function toggleRecordingHideHudOnRecord() {
        recHideHudOnRecord = !recHideHudOnRecord;
    }

    function setRecordingMicDevice(devName) {
        const clean = String(devName || "").trim();
        recMicDevice = clean;
        recMicManualSelected = (clean.length > 0);
    }

    function recordingActiveMicShortLabel() {
        if (!recMicDevice || recMicDevice.length === 0) {
            return recDefaultMicDesc.length > 0
                ? ("Predet. · " + recDefaultMicDesc)
                : "Predeterminado";
        }
        const list = recMicSources || [];
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].devName === recMicDevice && list[i].devDesc) {
                return String(list[i].devDesc);
            }
        }
        return "Micrófono";
    }

    // Opciones de grabación de vídeo
    property string recSourceMode: "portal" // "portal" | "screen" | "region"
    property int recFps: 60                 // 30 | 60
    property string recQuality: "very_high" // "high" | "very_high" | "ultra"
    property bool recShowCursor: true
    property int recCountdownSec: 0         // 0 | 3
    property string recRegionGeom: ""
    property string recMonitorName: ""

    function setRecordingSourceMode(mode) {
        const m = (mode === "screen" || mode === "region" || mode === "portal") ? mode : "portal";
        recSourceMode = m;
        recHideHudOnRecord = (m !== "portal");
    }

    function resetRecordingPortalSource() {
        Quickshell.execDetached([
            "sh", "-c",
            "rm -f \"$HOME/.config/gpu-screen-recorder/restore_token\""
        ]);
        Quickshell.execDetached([
            "notify-send", "-a", "Nimbo Studio",
            "Fuente de Portal restablecida",
            "Al iniciar la próxima grabación podrás elegir monitor, ventana o región."
        ]);
    }

    readonly property string recordingElapsedText: formatRecordingDuration(recordingElapsedSec)

    function formatRecordingDuration(secVal) {
        const sTotal = Math.max(0, Math.floor(Number(secVal) || 0));
        const hrs = Math.floor(sTotal / 3600);
        const mins = Math.floor((sTotal % 3600) / 60);
        const secs = sTotal % 60;
        const mm = (mins < 10 ? "0" : "") + String(mins);
        const ss = (secs < 10 ? "0" : "") + String(secs);
        if (hrs > 0) return String(hrs) + ":" + mm + ":" + ss;
        return mm + ":" + ss;
    }

    property var recordingTickTimer: Timer {
        interval: 1000
        repeat: true
        running: svc.isRecordingScreen && !svc.isRecordingPaused && !svc.isRecordingStarting && !svc.isRecordingStopping
        onTriggered: svc.recordingElapsedSec = svc.recordingElapsedSec + 1
    }

    property var recordingCountdownTimer: Timer {
        interval: 1000
        repeat: true
        onTriggered: {
            if (svc.recordingCountdownRemaining > 1) {
                svc.recordingCountdownRemaining = svc.recordingCountdownRemaining - 1;
            } else {
                svc.recordingCountdownRemaining = 0;
                stop();
                svc.recordingHudVisible = !svc.recHideHudOnRecord;
                svc.recordingPreCaptureTimer.restart();
            }
        }
    }

    property var recordingPreCaptureTimer: Timer {
        interval: 220
        repeat: false
        onTriggered: svc._launchScreenRecorderNow()
    }

    property var recordingSavedBannerTimer: Timer {
        interval: 8000
        repeat: false
        onTriggered: svc.recordingSavedBannerVisible = false
    }

    property var screenRecordProc: Process {
        property string statusTag: ""
        property string statusPayload: ""
        onStarted: {
            statusTag = "";
            statusPayload = "";
        }
        stdout: SplitParser {
            onRead: line => {
                const raw = String(line || "").trim();
                if (raw.length === 0) return;
                const sep = raw.indexOf("|");
                const tag = sep >= 0 ? raw.substring(0, sep) : raw;
                const payload = sep >= 0 ? raw.substring(sep + 1) : "";
                if (tag === "STARTED") {
                    svc.isRecordingStarting = false;
                    if (payload.length > 0) svc.recordingOutputPath = payload;
                } else if (tag === "SAVED" || tag === "DISCARDED" || tag === "CANCELLED" || tag === "ERR") {
                    svc.screenRecordProc.statusTag = tag;
                    svc.screenRecordProc.statusPayload = payload;
                }
            }
        }
        onExited: _code => {
            const elapsedSnap = svc.recordingElapsedSec;
            svc.isRecordingScreen = false;
            svc.isRecordingPaused = false;
            svc.isRecordingStarting = false;
            svc.isRecordingStopping = false;
            svc.recordingCountdownRemaining = 0;

            if (statusTag === "SAVED" && statusPayload.length > 0) {
                svc.lastRecordingPath = statusPayload;
                svc.lastRecordingDurationSec = elapsedSnap;
                svc.recordingSavedBannerVisible = true;
                svc.recordingSavedBannerTimer.restart();
                const slash = statusPayload.lastIndexOf("/");
                const fname = slash >= 0 ? statusPayload.substring(slash + 1) : statusPayload;
                Quickshell.execDetached([
                    "notify-send", "-a", "Nimbo Studio",
                    "Grabación guardada",
                    "Archivo: " + fname + " (" + svc.formatRecordingDuration(elapsedSnap) + ")"
                ]);
            } else if (statusTag === "DISCARDED") {
                svc.recordingSavedBannerVisible = false;
                Quickshell.execDetached([
                    "notify-send", "-a", "Nimbo Studio",
                    "Grabación descartada",
                    "El clip temporal fue eliminado sin guardarse en disco."
                ]);
            } else if (statusTag === "ERR") {
                Quickshell.execDetached([
                    "notify-send", "-u", "critical", "-a", "Nimbo Studio",
                    "Error al grabar pantalla",
                    statusPayload || "No se pudo iniciar gpu-screen-recorder."
                ]);
            } else if (statusTag === "CANCELLED") {
                Quickshell.execDetached([
                    "notify-send", "-a", "Nimbo Studio",
                    "Grabación cancelada",
                    "La sesión se cerró antes de generar fotogramas."
                ]);
            }
        }
    }

    function _applyLiveRecordingAudio(channel, vol, muted) {
        if (!isRecordingScreen) return;
        const volInt = (channel === "mic")
            ? _micVolumeInt(vol, recMicBoostDb)
            : Math.round(Math.max(0.0, Math.min(1.0, Number(vol) || 0)) * 65536);
        const muteFlag = muted ? "1" : "0";
        Quickshell.execDetached([
            "sh", "-c",
            "CH=\"$1\"; VOL_INT=\"$2\"; MUTE_FLAG=\"$3\"; " +
            "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo_rec\"; " +
            "if [ ! -f \"$UID_DIR/rec_pid\" ] || ! command -v pactl >/dev/null 2>&1; then exit 0; fi; " +
            "REC_PID=$(cat \"$UID_DIR/rec_pid\" 2>/dev/null); " +
            "if [ -z \"$REC_PID\" ]; then exit 0; fi; " +
            "IDS=$(pactl list source-outputs 2>/dev/null | awk -v pid=\"$REC_PID\" -v ch=\"$CH\" '" +
            "function flush() { " +
            "  if (cur != \"\" && p == pid) { " +
            "    is_desk = (a == \"gsr-default_output\"); " +
            "    if ((ch == \"desk\" && is_desk) || (ch == \"mic\" && !is_desk)) print cur; " +
            "  } " +
            "} " +
            "/^Source Output #/ { flush(); cur = substr($3, 2); p = \"\"; a = \"\"; next } " +
            "/application\\.process\\.id = / { gsub(/\"/, \"\", $3); p = $3; next } " +
            "/application\\.name = / { sub(/^.*application\\.name = \"/, \"\"); sub(/\".*$/, \"\"); a = $0; next } " +
            "END { flush() }'); " +
            "for id in $IDS; do " +
            "  pactl set-source-output-mute \"$id\" \"$MUTE_FLAG\" 2>/dev/null || true; " +
            "  pactl set-source-output-volume \"$id\" \"$VOL_INT\" 2>/dev/null || true; " +
            "done",
            "--",
            channel,
            String(volInt),
            muteFlag
        ]);
    }

    function _launchScreenRecorderNow() {
        if (screenRecordProc.running) return;
        isRecordingScreen = true;
        isRecordingPaused = false;
        isRecordingStarting = true;
        isRecordingStopping = false;
        recordingElapsedSec = 0;
        recordingOutputPath = "";
        const monFallback = recMonitorName
            ? recMonitorName
            : ((Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0] && Quickshell.screens[0].name)
                ? String(Quickshell.screens[0].name)
                : "screen");
        const safeFps = (recFps === 30) ? "30" : "60";
        const safeQual = (recQuality === "high" || recQuality === "ultra") ? recQuality : "very_high";
        const safeCursor = recShowCursor ? "yes" : "no";
        const deskVolInt = Math.round(Math.max(0.0, Math.min(1.0, Number(recDeskVol) || 0)) * 65536);
        const micVolInt = _micVolumeInt(recMicVol, recMicBoostDb);

        screenRecordProc.command = [
            "sh", "-c",
            "if ! command -v gpu-screen-recorder >/dev/null 2>&1; then " +
            "  printf 'ERR|gpu-screen-recorder no está instalado.\\n'; exit 1; " +
            "fi; " +
            "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo_rec\"; mkdir -p \"$UID_DIR\"; " +
            "SOCK=\"$UID_DIR/gsr.sock\"; " +
            "if [ -f \"$UID_DIR/dsp_pid\" ]; then " +
            "  OLD_DSP=$(cat \"$UID_DIR/dsp_pid\" 2>/dev/null); " +
            "  if [ -n \"$OLD_DSP\" ]; then kill \"$OLD_DSP\" 2>/dev/null || true; fi; " +
            "fi; " +
            "rm -f \"$UID_DIR/discard\" \"$UID_DIR/rec_pid\" \"$UID_DIR/dsp_pid\" \"$UID_DIR/mic_dsp.conf\" \"$UID_DIR/pw_modules\" \"$SOCK\"; " +
            "DSP_PID=\"\"; " +
            "cleanup_rec() { " +
            "  if [ -n \"$DSP_PID\" ]; then kill \"$DSP_PID\" 2>/dev/null || true; fi; " +
            "  rm -f \"$UID_DIR/rec_pid\" \"$UID_DIR/dsp_pid\" \"$UID_DIR/mic_dsp.conf\" \"$SOCK\"; " +
            "}; " +
            "trap cleanup_rec EXIT; " +
            "VID_DIR=\"${XDG_VIDEOS_DIR:-$HOME/Videos}/Recordings\"; mkdir -p \"$VID_DIR\"; " +
            "STAMP=$(date +'%Y-%m-%d_%H-%M-%S'); " +
            "OUT_MP4=\"$VID_DIR/Nimbo_Recording_$STAMP.mp4\"; " +
            "echo \"$OUT_MP4\" > \"$UID_DIR/final_file\"; " +
            "DESK_VOL_INT=\"$1\"; DESK_MUTE=\"$2\"; MIC_VOL_INT=\"$3\"; MIC_MUTE=\"$4\"; MIC_DEV=\"$5\"; " +
            "SRC_MODE=\"$6\"; REC_FPS=\"$7\"; REC_QUAL=\"$8\"; REC_CURSOR=\"$9\"; shift 9; " +
            "REC_MON=\"$1\"; REC_REGION=\"$2\"; MIC_NOISE_CANCEL=\"$3\"; " +
            "if [ -n \"$MIC_DEV\" ]; then MIC_SPEC=\"device:${MIC_DEV}\"; else MIC_SPEC=\"default_input\"; fi; " +
            "if [ \"$MIC_NOISE_CANCEL\" = \"true\" ] && command -v pipewire >/dev/null 2>&1 && " +
            "   { [ -f /usr/lib/spa-0.2/aec/libspa-aec-webrtc.so ] || [ -f /usr/lib64/spa-0.2/aec/libspa-aec-webrtc.so ]; }; then " +
            "  TARGET_MIC=\"$MIC_DEV\"; " +
            "  if [ -z \"$TARGET_MIC\" ] && command -v pactl >/dev/null 2>&1; then " +
            "    TARGET_MIC=$(pactl get-default-source 2>/dev/null || true); " +
            "  fi; " +
            "  TARGET_MIC=$(printf '%s' \"$TARGET_MIC\" | tr -d '\"\\r\\n\\\\'); " +
            "  TARGET_LINE=\"\"; " +
            "  if [ -n \"$TARGET_MIC\" ] && [ \"$TARGET_MIC\" != \"nimbo_rec_clean_mic\" ]; then " +
            "    TARGET_LINE=\"target.object = \\\"${TARGET_MIC}\\\"\"; " +
            "  fi; " +
            "  printf '%s\\n' " +
            "    'context.properties = { log.level = 0 }' " +
            "    'context.spa-libs = {' " +
            "    '  audio.convert.* = audioconvert/libspa-audioconvert' " +
            "    '  support.* = support/libspa-support' " +
            "    '}' " +
            "    'context.modules = [' " +
            "    '  { name = libpipewire-module-rt args = { nice.level = -11 } flags = [ ifexists nofail ] }' " +
            "    '  { name = libpipewire-module-protocol-native }' " +
            "    '  { name = libpipewire-module-client-node }' " +
            "    '  { name = libpipewire-module-adapter }' " +
            "    '  { name = libpipewire-module-echo-cancel' " +
            "    '    args = {' " +
            "    '      library.name = aec/libspa-aec-webrtc' " +
            "    '      monitor.mode = true' " +
            "    '      aec.args = {' " +
            "    '        webrtc.gain_control = true' " +
            "    '        webrtc.noise_suppression = true' " +
            "    '        webrtc.transient_suppression = true' " +
            "    '        webrtc.high_pass_filter = true' " +
            "    '        webrtc.voice_detection = false' " +
            "    '      }' " +
            "    '      capture.props = {' " +
            "    '        node.name = \"nimbo_rec_mic_in\"' " +
            "    '        node.description = \"Nimbo Mic DSP Input\"' " +
            "    '        node.passive = true' " +
            "    \"        ${TARGET_LINE}\" " +
            "    '      }' " +
            "    '      source.props = {' " +
            "    '        node.name = \"nimbo_rec_clean_mic\"' " +
            "    '        node.description = \"Nimbo Clean Mic\"' " +
            "    '        media.class = Audio/Source' " +
            "    '        audio.channels = 1' " +
            "    '        audio.position = [ MONO ]' " +
            "    '      }' " +
            "    '    }' " +
            "    '  }' " +
            "    ']' > \"$UID_DIR/mic_dsp.conf\"; " +
            "  pipewire -c \"$UID_DIR/mic_dsp.conf\" >/dev/null 2>&1 & " +
            "  DSP_PID=$!; echo \"$DSP_PID\" > \"$UID_DIR/dsp_pid\"; " +
            "  DSP_READY=0; " +
            "  for _ in $(seq 1 30); do " +
            "    kill -0 \"$DSP_PID\" 2>/dev/null || break; " +
            "    if command -v pactl >/dev/null 2>&1 && pactl list short sources 2>/dev/null | grep -q '[[:space:]]nimbo_rec_clean_mic[[:space:]]'; then " +
            "      DSP_READY=1; break; " +
            "    fi; " +
            "    sleep 0.05; " +
            "  done; " +
            "  if [ \"$DSP_READY\" -eq 1 ]; then " +
            "    MIC_SPEC=\"device:nimbo_rec_clean_mic\"; " +
            "  else " +
            "    kill \"$DSP_PID\" 2>/dev/null || true; DSP_PID=\"\"; " +
            "    rm -f \"$UID_DIR/dsp_pid\" \"$UID_DIR/mic_dsp.conf\"; " +
            "  fi; " +
            "fi; " +
            "AUDIO_MIX=\"default_output|${MIC_SPEC}\"; " +
            "set --; " +
            "if [ \"$SRC_MODE\" = \"portal\" ]; then " +
            "  mkdir -p \"$HOME/.config/gpu-screen-recorder\"; " +
            "  set -- \"$@\" -w portal -restore-portal-session yes; " +
            "elif [ \"$SRC_MODE\" = \"region\" ] && [ -n \"$REC_REGION\" ]; then " +
            "  set -- \"$@\" -w region -region \"$REC_REGION\"; " +
            "else " +
            "  set -- \"$@\" -w \"${REC_MON:-screen}\"; " +
            "fi; " +
            "set -- \"$@\" -c mp4 -f \"$REC_FPS\" -q \"$REC_QUAL\" -k h264 -cursor \"$REC_CURSOR\" -ac aac -a \"$AUDIO_MIX\" -ipc \"$SOCK\" -o \"$OUT_MP4\"; " +
            "gpu-screen-recorder \"$@\" >/dev/null 2>&1 & " +
            "REC_PID=$!; " +
            "echo \"$REC_PID\" > \"$UID_DIR/rec_pid\"; " +
            "READY=0; ITER=0; " +
            "while kill -0 \"$REC_PID\" 2>/dev/null; do " +
            "  if command -v gsr-cli >/dev/null 2>&1; then " +
            "    if gsr-cli -ipc \"$SOCK\" status >/dev/null 2>&1; then READY=1; break; fi; " +
            "  elif [ -S \"$SOCK\" ]; then " +
            "    READY=1; break; " +
            "  fi; " +
            "  ITER=$((ITER + 1)); " +
            "  if [ \"$SRC_MODE\" != \"portal\" ] && [ \"$ITER\" -ge 60 ]; then break; fi; " +
            "  sleep 0.05; " +
            "done; " +
            "if kill -0 \"$REC_PID\" 2>/dev/null; then " +
            "  printf 'STARTED|%s\\n' \"$OUT_MP4\"; " +
            "  ( " +
            "    if command -v pactl >/dev/null 2>&1; then " +
            "      DM=$([ \"$DESK_MUTE\" = \"true\" ] && echo 1 || echo 0); " +
            "      MM=$([ \"$MIC_MUTE\" = \"true\" ] && echo 1 || echo 0); " +
            "      GOT_DESK=0; GOT_MIC=0; " +
            "      sync_streams() { " +
            "        FOUND=$(pactl list source-outputs 2>/dev/null | awk -v pid=\"$REC_PID\" '" +
            "        function flush() { if (cur != \"\" && p == pid) print ((a == \"gsr-default_output\") ? \"D\" : \"M\") \"|\" cur } " +
            "        /^Source Output #/ { flush(); cur = substr($3, 2); p = \"\"; a = \"\"; next } " +
            "        /application\\.process\\.id = / { gsub(/\"/, \"\", $3); p = $3; next } " +
            "        /application\\.name = / { sub(/^.*application\\.name = \"/, \"\"); sub(/\".*$/, \"\"); a = $0; next } " +
            "        END { flush() }'); " +
            "        for row in $FOUND; do " +
            "          kind=\"${row%%|*}\"; sid=\"${row##*|}\"; " +
            "          if [ \"$kind\" = \"D\" ]; then " +
            "            pactl set-source-output-mute \"$sid\" \"$DM\" 2>/dev/null || true; " +
            "            pactl set-source-output-volume \"$sid\" \"$DESK_VOL_INT\" 2>/dev/null || true; " +
            "            GOT_DESK=1; " +
            "          elif [ \"$kind\" = \"M\" ]; then " +
            "            pactl set-source-output-mute \"$sid\" \"$MM\" 2>/dev/null || true; " +
            "            pactl set-source-output-volume \"$sid\" \"$MIC_VOL_INT\" 2>/dev/null || true; " +
            "            GOT_MIC=1; " +
            "          fi; " +
            "        done; " +
            "      }; " +
            "      for _ in $(seq 1 100); do " +
            "        kill -0 \"$REC_PID\" 2>/dev/null || break; " +
            "        sync_streams; " +
            "        if [ \"$GOT_DESK\" -eq 1 ] && [ \"$GOT_MIC\" -eq 1 ]; then " +
            "          sleep 0.2; " +
            "          kill -0 \"$REC_PID\" 2>/dev/null && sync_streams; " +
            "          break; " +
            "        fi; " +
            "        sleep 0.05; " +
            "      done; " +
            "    fi " +
            "  ) >/dev/null 2>&1 & " +
            "  wait \"$REC_PID\" || true; " +
            "else " +
            "  wait \"$REC_PID\" || true; " +
            "  if [ \"$SRC_MODE\" = \"portal\" ]; then " +
            "    printf 'CANCELLED\\n'; exit 0; " +
            "  fi; " +
            "  printf 'ERR|No se pudo iniciar gpu-screen-recorder (verifica fuente o portal Wayland).\\n'; " +
            "  exit 1; " +
            "fi; " +
            "if [ -f \"$UID_DIR/discard\" ]; then " +
            "  rm -f \"$OUT_MP4\" \"$UID_DIR/discard\"; " +
            "  printf 'DISCARDED\\n'; " +
            "elif [ -s \"$OUT_MP4\" ]; then " +
            "  printf 'SAVED|%s\\n' \"$OUT_MP4\"; " +
            "else " +
            "  rm -f \"$OUT_MP4\"; " +
            "  printf 'CANCELLED\\n'; " +
            "fi",
            "--",
            String(deskVolInt),
            recDeskMute ? "true" : "false",
            String(micVolInt),
            recMicMute ? "true" : "false",
            recMicDevice,
            recSourceMode,
            safeFps,
            safeQual,
            safeCursor,
            monFallback,
            recRegionGeom,
            recMicNoiseCancel ? "true" : "false"
        ];
        screenRecordProc.running = true;
    }

    function startScreenRecording(optRegionGeom) {
        if (isRecordingScreen) {
            stopScreenRecording(false);
            return;
        }
        if (recordingCountdownRemaining > 0 || recordingPreCaptureTimer.running) {
            cancelRecordingCountdown();
            return;
        }
        recRegionGeom = (typeof optRegionGeom === "string") ? optRegionGeom.trim() : "";
        if (theme) theme.screenshotStudioOpen = false;
        recordingSavedBannerVisible = false;
        recordingSavedBannerTimer.stop();
        recordingElapsedSec = 0;
        isRecordingPaused = false;
        if (recCountdownSec > 0) {
            recordingHudVisible = true;
            recordingCountdownRemaining = recCountdownSec;
            recordingCountdownTimer.restart();
        } else {
            recordingHudVisible = !recHideHudOnRecord;
            recordingPreCaptureTimer.restart();
        }
    }

    function cancelRecordingCountdown() {
        recordingCountdownTimer.stop();
        recordingPreCaptureTimer.stop();
        recordingCountdownRemaining = 0;
    }

    function pauseResumeScreenRecording() {
        if (!isRecordingScreen || isRecordingStarting || isRecordingStopping) return;
        const nextPaused = !isRecordingPaused;
        isRecordingPaused = nextPaused;
        Quickshell.execDetached([
            "sh", "-c",
            "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo_rec\"; " +
            "SOCK=\"$UID_DIR/gsr.sock\"; " +
            "if command -v gsr-cli >/dev/null 2>&1 && [ -S \"$SOCK\" ]; then " +
            "  gsr-cli -ipc \"$SOCK\" set-paused \"$1\" >/dev/null 2>&1 || true; " +
            "elif [ -f \"$UID_DIR/rec_pid\" ]; then " +
            "  REC_PID=$(cat \"$UID_DIR/rec_pid\" 2>/dev/null); " +
            "  if [ -n \"$REC_PID\" ] && kill -0 \"$REC_PID\" 2>/dev/null; then " +
            "    kill -USR2 \"$REC_PID\" 2>/dev/null || true; " +
            "  fi; " +
            "fi",
            "--",
            nextPaused ? "true" : "false"
        ]);
    }

    function stopScreenRecording(discard) {
        if (recordingCountdownRemaining > 0 || recordingPreCaptureTimer.running) {
            cancelRecordingCountdown();
            return;
        }
        const wantDiscard = (discard === true);
        if (!screenRecordProc.running) {
            isRecordingScreen = false;
            isRecordingPaused = false;
            isRecordingStarting = false;
            isRecordingStopping = false;
            return;
        }
        if (isRecordingStopping) return;
        isRecordingStopping = true;
        Quickshell.execDetached([
            "sh", "-c",
            "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo_rec\"; " +
            "mkdir -p \"$UID_DIR\"; " +
            "SOCK=\"$UID_DIR/gsr.sock\"; " +
            "if [ \"$1\" = \"1\" ]; then : > \"$UID_DIR/discard\"; fi; " +
            "REC_PID=\"\"; " +
            "if [ -f \"$UID_DIR/rec_pid\" ]; then REC_PID=$(cat \"$UID_DIR/rec_pid\" 2>/dev/null); fi; " +
            "if command -v gsr-cli >/dev/null 2>&1 && [ -S \"$SOCK\" ]; then " +
            "  gsr-cli -ipc \"$SOCK\" stop >/dev/null 2>&1 || true; " +
            "fi; " +
            "if [ -n \"$REC_PID\" ] && kill -0 \"$REC_PID\" 2>/dev/null; then " +
            "  for _ in 1 2 3 4 5; do kill -0 \"$REC_PID\" 2>/dev/null || exit 0; sleep 0.05; done; " +
            "  kill -TERM \"$REC_PID\" 2>/dev/null || true; " +
            "  for _ in $(seq 1 15); do kill -0 \"$REC_PID\" 2>/dev/null || exit 0; sleep 0.1; done; " +
            "  kill -9 \"$REC_PID\" 2>/dev/null || true; " +
            "fi",
            "--",
            wantDiscard ? "1" : "0"
        ]);
    }

    function toggleRecordingDeskMute() {
        recDeskMute = !recDeskMute;
        _applyLiveRecordingAudio("desk", recDeskVol, recDeskMute);
    }

    function toggleRecordingMicMute() {
        recMicMute = !recMicMute;
        _applyLiveRecordingAudio("mic", recMicVol, recMicMute);
    }

    function setRecordingDeskVolume(vol) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(vol) || 0));
        recDeskMute = false;
        recDeskVol = clamped;
        _applyLiveRecordingAudio("desk", clamped, false);
    }

    function setRecordingMicVolume(vol) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(vol) || 0));
        recMicMute = false;
        recMicVol = clamped;
        _applyLiveRecordingAudio("mic", clamped, false);
    }

    function toggleRecordingHud() {
        recordingHudVisible = !recordingHudVisible;
    }

    function cycleRecordingHudAnchor() {
        if (recordingHudAnchor === "top") recordingHudAnchor = "top-right";
        else if (recordingHudAnchor === "top-right") recordingHudAnchor = "top-left";
        else if (recordingHudAnchor === "top-left") recordingHudAnchor = "bottom";
        else recordingHudAnchor = "top";
    }

    function dismissRecordingSavedBanner() {
        recordingSavedBannerTimer.stop();
        recordingSavedBannerVisible = false;
    }

    function openLastRecording() {
        if (!lastRecordingPath) return;
        Quickshell.execDetached(["xdg-open", lastRecordingPath]);
        dismissRecordingSavedBanner();
    }

    function openRecordingsFolder() {
        if (!lastRecordingPath) return;
        const slash = lastRecordingPath.lastIndexOf("/");
        const dir = slash > 0 ? lastRecordingPath.substring(0, slash) : lastRecordingPath;
        Quickshell.execDetached(["xdg-open", dir]);
        dismissRecordingSavedBanner();
    }

    function copyLastRecordingPath() {
        if (!lastRecordingPath) return;
        Quickshell.execDetached(["wl-copy", "--", lastRecordingPath]);
        Quickshell.execDetached(["notify-send", "-a", "Nimbo Studio", "Ruta de vídeo copiada", lastRecordingPath]);
        dismissRecordingSavedBanner();
    }
}
