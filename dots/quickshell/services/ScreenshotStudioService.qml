import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 8B. MOTOR DE CAPTURAS DE PANTALLA Y GRABACIÓN DE VÍDEO (NIMBO STUDIO)
    //     Independiente de `activeOverlay` para no cerrar ninguna ventana del shell
    // =========================================================================
    property bool screenshotStudioOpen: false
    property string screenshotFreezePath: ((theme && theme.runtimeDir) ? theme.runtimeDir : "/tmp") + "/nimbo_screenshot_freeze.png"
    property int screenshotFreezeToken: 0
    property string screenshotInitialMode: "region" // "region" | "full" | "window" | "video"
    property string pendingScreenshotMode: "region"
    property var screenshotWindowList: []
    property var screenshotActiveWindowRect: null
    property real screenshotMonitorScale: 1.0
    property int screenshotMonitorPhysW: 1920
    property int screenshotMonitorPhysH: 1080
    property int screenshotMonitorLogicalX: 0
    property int screenshotMonitorLogicalY: 0

    // Memoria de la última región seleccionada en la sesión
    property real screenshotLastX: 0
    property real screenshotLastY: 0
    property real screenshotLastW: 0
    property real screenshotLastH: 0


    property var screenshotPostCopyTimer: Timer {
        interval: 450
        repeat: false
        onTriggered: { if (svc.theme) svc.theme.refreshClipboardHistory(); }
    }

    function closeScreenshotStudio(refreshClip) {
        screenshotStudioOpen = false;
        if (refreshClip) {
            screenshotPostCopyTimer.restart();
        }
    }

    property var screenshotFreezeProc: Process {
        property string rawOut: ""
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { svc.screenshotFreezeProc.rawOut += data; }
        }
        onExited: {
            const payload = svc.screenshotFreezeProc.rawOut;
            svc.screenshotFreezeProc.rawOut = "";
            const parts = payload.split("---NIMBO_SEP---");
            if (parts.length >= 1) {
                const pPath = (parts[0] || "").trim();
                if (pPath.length > 0) {
                    svc.screenshotFreezePath = pPath;
                }
            }

            let monX = 0;
            let monY = 0;
            let monScale = 1.0;
            let monPhysW = 1920;
            let monPhysH = 1080;
            let actWsName = "";
            if (parts.length >= 6) {
                try {
                    const mons = JSON.parse((parts[5] || "").trim());
                    if (Array.isArray(mons) && mons.length > 0) {
                        let m = mons[0];
                        for (let mi = 0; mi < mons.length; mi++) {
                            if (mons[mi] && mons[mi].focused) {
                                m = mons[mi];
                                break;
                            }
                        }
                        if (svc.theme) svc.theme.recMonitorName = String(m.name || "").trim();
                        monX = Number(m.x) || 0;
                        monY = Number(m.y) || 0;
                        monScale = Math.max(0.5, Number(m.scale) || 1.0);
                        const tr = Number(m.transform) || 0;
                        const rawW = Number(m.width) || 1920;
                        const rawH = Number(m.height) || 1080;
                        monPhysW = (tr % 2 === 1) ? rawH : rawW;
                        monPhysH = (tr % 2 === 1) ? rawW : rawH;
                        const specName = (m.specialWorkspace && m.specialWorkspace.name) ? String(m.specialWorkspace.name).trim() : "";
                        const normName = (m.activeWorkspace && m.activeWorkspace.name) ? String(m.activeWorkspace.name).trim() : "";
                        actWsName = specName.length > 0 ? specName : normName;
                    }
                } catch (e) {}
            }
            if (Math.abs(svc.screenshotMonitorScale - monScale) > 0.01) {
                svc.screenshotLastX = 0;
                svc.screenshotLastY = 0;
                svc.screenshotLastW = 0;
                svc.screenshotLastH = 0;
            }
            svc.screenshotMonitorScale = monScale;
            svc.screenshotMonitorPhysW = monPhysW;
            svc.screenshotMonitorPhysH = monPhysH;
            svc.screenshotMonitorLogicalX = monX;
            svc.screenshotMonitorLogicalY = monY;

            let actRect = null;
            if (parts.length >= 2) {
                try {
                    const actObj = JSON.parse((parts[1] || "").trim());
                    if (actObj && actObj.at && actObj.size && actObj.size[0] > 10 && actObj.size[1] > 10) {
                        if (!actWsName && actObj.workspace && actObj.workspace.name) {
                            actWsName = String(actObj.workspace.name).trim();
                        }
                        actRect = {
                            x: (Number(actObj.at[0]) || 0) - monX,
                            y: (Number(actObj.at[1]) || 0) - monY,
                            w: Number(actObj.size[0]) || 0,
                            h: Number(actObj.size[1]) || 0,
                            title: String(actObj.title || actObj.class || "Ventana"),
                            appClass: String(actObj.class || "")
                        };
                    }
                } catch (e) {}
            }

            const winList = [];

            // Superficies LayerShell de Nimbo abiertas (Portapapeles/Emojis, Lanzador, Ajustes, Centro de Control, etc.)
            if (parts.length >= 5) {
                try {
                    const layersObj = JSON.parse((parts[4] || "").trim());
                    const monKeys = Object.keys(layersObj || {});
                    for (let mk = 0; mk < monKeys.length; mk++) {
                        const lvls = (layersObj[monKeys[mk]] && layersObj[monKeys[mk]].levels) ? layersObj[monKeys[mk]].levels : {};
                        const lvlKeys = ["3", "2"];
                        for (let lk = 0; lk < lvlKeys.length; lk++) {
                            const arr = lvls[lvlKeys[lk]] || [];
                            for (let li = 0; li < arr.length; li++) {
                                const ls = arr[li];
                                if (!ls || !ls.namespace) continue;
                                const ns = String(ls.namespace);
                                if (ns === "nimbo-backdrop" || ns === "nimbo-screenshot" || ns === "nimbo-recording-hud" || ns === "waywallen-wallpaper") continue;
                                if (Number(ls.w) > 40 && Number(ls.h) > 40) {
                                    const lRect = {
                                        x: Number(ls.x) || 0,
                                        y: Number(ls.y) || 0,
                                        w: Number(ls.w) || 0,
                                        h: Number(ls.h) || 0,
                                        title: "Nimbo · " + ns.replace(/^nimbo-/, "").toUpperCase(),
                                        appClass: ns
                                    };
                                    winList.push(lRect);
                                    if (ns.indexOf("nimbo-") === 0 && ns !== "nimbo-bar") {
                                        actRect = lRect;
                                    }
                                }
                            }
                        }
                    }
                } catch (e) {}
            }

            if (parts.length >= 3) {
                try {
                    const clients = JSON.parse((parts[2] || "").trim());
                    if (Array.isArray(clients)) {
                        for (let i = 0; i < clients.length; i++) {
                            const c = clients[i];
                            if (!c || c.hidden || !c.mapped || !c.at || !c.size) continue;
                            if (c.size[0] < 24 || c.size[1] < 24) continue;
                            const cWsName = (c.workspace && c.workspace.name) ? String(c.workspace.name).trim() : "";
                            if (actWsName.length > 0 && cWsName !== actWsName && !c.pinned) continue;
                            winList.push({
                                x: (Number(c.at[0]) || 0) - monX,
                                y: (Number(c.at[1]) || 0) - monY,
                                w: Number(c.size[0]) || 0,
                                h: Number(c.size[1]) || 0,
                                title: String(svc.actObjTitleFallback(c)),
                                appClass: String(c.class || "")
                            });
                        }
                    }
                } catch (e) {}
            }
            svc.screenshotActiveWindowRect = actRect;
            svc.screenshotWindowList = winList;

            if (parts.length >= 4) {
                const micLines = (parts[3] || "").trim().split("\n");
                const availMics = [];
                const fallbackMics = [];
                let defaultDesc = "";
                let curValid = false;
                for (let m = 0; m < micLines.length; m++) {
                    const line = micLines[m].trim();
                    if (!line) continue;
                    const segs = line.split("|");
                    if (segs.length >= 2 && segs[0].length > 0) {
                        const dev = segs[0];
                        const rawDesc = segs[1];
                        const isDef = (segs.length >= 3 && segs[2] === "1");
                        const isUnavail = (segs.length >= 4 && segs[3] === "1");
                        const isMuted = (segs.length >= 5 && segs[4] === "1");
                        const labelDesc = rawDesc + (isMuted ? " (silenciado)" : "");
                        if (isDef && !defaultDesc) {
                            defaultDesc = rawDesc;
                        }
                        const entry = {
                            devName: dev,
                            devDesc: labelDesc,
                            isDefault: isDef
                        };
                        if (!isUnavail) {
                            availMics.push(entry);
                        } else {
                            fallbackMics.push(entry);
                        }
                    }
                }
                const pickedList = availMics.length > 0 ? availMics : fallbackMics;
                pickedList.sort(function(a, b) {
                    if (a.isDefault !== b.isDefault) return a.isDefault ? -1 : 1;
                    return 0;
                });
                if (!defaultDesc && pickedList.length > 0) {
                    defaultDesc = pickedList[0].devDesc;
                }
                const mics = [{
                    devName: "",
                    devDesc: defaultDesc.length > 0 ? ("Predeterminado · " + defaultDesc) : "Predeterminado del sistema"
                }];
                for (let k = 0; k < pickedList.length; k++) {
                    mics.push({ devName: pickedList[k].devName, devDesc: pickedList[k].devDesc });
                    if (svc.theme && svc.theme.recMicDevice === pickedList[k].devName) curValid = true;
                }
                if (svc.theme) {
                    svc.theme.recDefaultMicDesc = defaultDesc;
                    svc.theme.recMicSources = mics;
                    if (!svc.theme.recMicManualSelected || !curValid) {
                        svc.theme.recMicDevice = "";
                        svc.theme.recMicManualSelected = false;
                    }
                }
            }

            svc.screenshotInitialMode = svc.pendingScreenshotMode;
            svc.screenshotFreezeToken = svc.screenshotFreezeToken + 1;
            svc.screenshotStudioOpen = true;
        }
    }

    function actObjTitleFallback(c) {
        return (c && (c.title || c.class)) ? (c.title || c.class) : "Ventana";
    }

    function openScreenshot(mode) {
        const targetMode = mode || "region";
        if (targetMode === "video" && (theme.isRecordingScreen || theme.recordingCountdownRemaining > 0)) {
            theme.recordingHudVisible = true;
            return;
        }
        if (screenshotStudioOpen) {
            screenshotStudioOpen = false;
            return;
        }
        pendingScreenshotMode = targetMode;
        if (!screenshotFreezeProc.running) {
            const slotIdx = (screenshotFreezeToken + 1) % 2;
            const scrName = (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0] && Quickshell.screens[0].name)
                ? String(Quickshell.screens[0].name)
                : "";
            screenshotFreezeProc.rawOut = "";
            screenshotFreezeProc.command = [
                "sh", "-c",
                "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\"; " +
                "OUT_PNG=\"$UID_DIR/nimbo_screenshot_freeze_${1}.png\"; " +
                "PREF_MON=\"$2\"; " +
                "if [ -n \"$PREF_MON\" ]; then " +
                "  grim -l 1 -o \"$PREF_MON\" \"$OUT_PNG\" 2>/dev/null || grim -l 1 \"$OUT_PNG\" 2>/dev/null; " +
                "else " +
                "  grim -l 1 \"$OUT_PNG\" 2>/dev/null; " +
                "fi; " +
                "cp -f \"$OUT_PNG\" \"$UID_DIR/nimbo_screenshot_freeze.png\" 2>/dev/null || true; " +
                "printf '%s\\n---NIMBO_SEP---\\n' \"$OUT_PNG\"; " +
                "hyprctl activewindow -j 2>/dev/null || echo '{}'; " +
                "printf '\\n---NIMBO_SEP---\\n'; " +
                "hyprctl clients -j 2>/dev/null || echo '[]'; " +
                "printf '\\n---NIMBO_SEP---\\n'; " +
                "if command -v pactl >/dev/null 2>&1; then " +
                "  DEF_SRC=$(pactl get-default-source 2>/dev/null || true); " +
                "  pactl list sources 2>/dev/null | awk -v def_src=\"$DEF_SRC\" '" +
                "  function flush() { " +
                "    if (name != \"\" && name !~ /\\.monitor$/ && name != \"nimbo_rec_clean_mic\") { " +
                "      is_def = (name == def_src) ? 1 : 0; " +
                "      is_unavail = (aport != \"\" && (aport in port_unavail)) ? 1 : 0; " +
                "      gsub(/\\|/, \"-\", desc); " +
                "      printf \"%s|%s|%d|%d|%d\\n\", name, desc, is_def, is_unavail, muted; " +
                "    } " +
                "  } " +
                "  /^Source #/ { flush(); name=\"\"; desc=\"\"; muted=0; aport=\"\"; in_ports=0; split(\"\", port_unavail); next } " +
                "  /^\\tPorts:/ { in_ports=1; next } " +
                "  /^\\t[A-Za-z]/ { in_ports=0 } " +
                "  /^[[:space:]]*Name:/ { name=$2; next } " +
                "  /^[[:space:]]*Description:/ { sub(/^[[:space:]]*Description:[[:space:]]*/, \"\"); desc=$0; next } " +
                "  /^[[:space:]]*Mute:/ { muted=($2 == \"yes\" ? 1 : 0); next } " +
                "  /^[[:space:]]*Active Port:/ { sub(/^[[:space:]]*Active Port:[[:space:]]*/, \"\"); aport=$0; next } " +
                "  in_ports && index($0, \"not available\") > 0 { " +
                "    cidx = index($0, \":\"); " +
                "    if (cidx > 0) { " +
                "      pname = substr($0, 1, cidx - 1); " +
                "      gsub(/^[[:space:]]+|[[:space:]]+$/, \"\", pname); " +
                "      port_unavail[pname] = 1; " +
                "    } " +
                "  } " +
                "  END { flush() }'; " +
                "fi; " +
                "printf '\\n---NIMBO_SEP---\\n'; " +
                "hyprctl layers -j 2>/dev/null || echo '{}'; " +
                "printf '\\n---NIMBO_SEP---\\n'; " +
                "hyprctl monitors -j 2>/dev/null || echo '[]'",
                "--",
                String(slotIdx),
                scrName
            ];
            screenshotFreezeProc.running = true;
        }
    }

    function toggleScreenshot() {
        openScreenshot("region");
    }

}
