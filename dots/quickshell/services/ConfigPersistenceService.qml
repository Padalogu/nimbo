import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 8. CONFIGURACIÓN DECLARATIVA ESTILO HYPRLAND (`dots/nimbo/nimbo.conf` + Hyprland Lua)
    // =========================================================================
    function showHyprFeedback(msg) {
        theme.hyprActionFeedback = msg || "";
        hyprFeedbackTimer.restart();
    }

    property var hyprFeedbackTimer: Timer {
        interval: 3400
        repeat: false
        onTriggered: {
            if (!svc.theme) return;
            svc.theme.hyprActionFeedback = "";
        }
    }

    property var hyprSyncTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: svc.applyHyprlandLiveOnly(false)
    }

    function scheduleHyprSync() {
        if (!theme.configLoaded || theme._loadingConfig) return;
        hyprSyncTimer.restart();
    }

    function commitAllSettingsNow() {
        if (!theme.configLoaded) return;
        configSaveTimer.stop();
        hyprSyncTimer.stop();
        theme.unsavedChangesCount = 0;
        saveNimboConfigNow();
        applyHyprlandLiveOnly(true);
        showHyprFeedback("✓ Cambios guardados y aplicados en Nimbo y Hyprland");
        hyprMonitorsTimer.restart();
        hyprOptionsRefreshTimer.restart();
    }

    function discardUnsavedSettings() {
        theme.unsavedChangesCount = 0;
        loadNimboConfig();
        showHyprFeedback("Cambios descartados · Restaurado desde nimbo.conf");
    }

    property var hyprOptionsRefreshTimer: Timer {
        interval: 380
        repeat: false
        onTriggered: svc.refreshAllHyprOptions()
    }

    function buildCustomOverridesLuaFragment() {
        const raw = (theme.hyprCustomOverridesStr || "").trim();
        let lines = [];
        if (raw.length > 0) {
            const pairs = raw.split(";;");
            for (let i = 0; i < pairs.length; i++) {
                const p = pairs[i].trim();
                if (!p) continue;
                const eq = p.indexOf("=");
                if (eq === -1) continue;
                const key = p.slice(0, eq).trim();
                const val = p.slice(eq + 1).trim();
                if (!key) continue;
                const segs = key.split(/[:.]/).map(s => s.trim().replace(/-/g, "_")).filter(Boolean);
                if (segs.length === 0) continue;

                let luaVal = "''";
                const low = val.toLowerCase();
                if (low === "true" || low === "yes" || low === "on") luaVal = "true";
                else if (low === "false" || low === "no" || low === "off") luaVal = "false";
                else if (/^-?\d+(\.\d+)?$/.test(val)) luaVal = val;
                else luaVal = "'" + theme.escapeLuaString(val) + "'";

                let expr = luaVal;
                for (let j = segs.length - 1; j >= 0; j--) {
                    const k = segs[j];
                    if (/^[a-zA-Z_][a-zA-Z0-9_]*$/.test(k)) {
                        expr = "{ " + k + " = " + expr + " }";
                    } else {
                        expr = "{ ['" + theme.escapeLuaString(k) + "'] = " + expr + " }";
                    }
                }
                lines.push("pcall(function() hl.config(" + expr + ") end)");
            }
        }
        const binds = theme.customKeybindsList || [];
        for (let k = 0; k < binds.length; k++) {
            const b = binds[k];
            if (!b || !b.combo) continue;
            const execTarget = b.ipc
                ? ("quickshell ipc --any-display -c nimbo call nimbo " + b.ipc)
                : String(b.cmd || "").trim();
            if (!execTarget) continue;
            lines.push("pcall(function() hl.bind('" + theme.escapeLuaString(b.combo) + "', hl.dsp.exec_cmd('" + theme.escapeLuaString(execTarget) + "'), { locked = false }) end)");
        }
        return lines.join("\n");
    }

    function setAnyHyprOption(optName, newValStr) {
        const cleanKey = String(optName || "").trim();
        if (!cleanKey) return;
        const cleanVal = String(newValStr !== undefined && newValStr !== null ? newValStr : "").trim();
        const raw = (theme.hyprCustomOverridesStr || "").trim();
        const pairs = raw ? raw.split(";;") : [];
        const nextPairs = [];
        let replaced = false;
        for (let i = 0; i < pairs.length; i++) {
            const p = pairs[i].trim();
            if (!p) continue;
            const eq = p.indexOf("=");
            if (eq === -1) continue;
            const k = p.slice(0, eq).trim();
            if (k === cleanKey) {
                nextPairs.push(cleanKey + "=" + cleanVal);
                replaced = true;
            } else {
                nextPairs.push(p);
            }
        }
        if (!replaced) {
            nextPairs.push(cleanKey + "=" + cleanVal);
        }
        theme.hyprCustomOverridesStr = nextPairs.join(";;");

        const curList = (theme.hyprAllOptionsList || []).slice();
        for (let j = 0; j < curList.length; j++) {
            if (curList[j] && curList[j].name === cleanKey) {
                curList[j] = Object.assign({}, curList[j], { current: cleanVal, value: cleanVal, modified: true });
                break;
            }
        }
        theme.hyprAllOptionsList = curList;
        showHyprFeedback("Opción preparada: " + cleanKey + " = " + cleanVal + " (Pulsa Guardar y Aplicar)");
    }

    function clearCustomHyprOverrides() {
        theme.hyprCustomOverridesStr = "";
        showHyprFeedback("Overrides personalizados limpiados (Pulsa Guardar y Aplicar)");
    }

    function hyprUnbindSpecFromCombo(combo) {
        const raw = String(combo || "").trim();
        if (!raw) return "";
        const parts = raw.split("+").map(s => s.trim()).filter(Boolean);
        if (parts.length === 0) return "";
        if (parts.length === 1) return ", " + parts[0];
        const keyPart = parts[parts.length - 1];
        const modParts = parts.slice(0, parts.length - 1).map(m => m.toUpperCase());
        return modParts.join(" ") + ", " + keyPart;
    }

    function addCustomKeybind(combo, title, kind, target) {
        const rawCombo = String(combo || "").replace(/[\r\n|;]/g, " ").trim();
        const comboParts = rawCombo.split("+").map(s => s.trim()).filter(Boolean);
        const cleanCombo = comboParts.join(" + ");
        const normKind = String(kind || "cmd").trim().toLowerCase();
        if (normKind !== "ipc" && normKind !== "cmd") return false;
        const cleanTarget = String(target || "").replace(/[\r\n]/g, " ").replace(/;;/g, ";").trim();
        if (!cleanCombo || !cleanTarget) return false;
        const cleanTitle = String(title || "").replace(/[\r\n|]/g, " ").replace(/;;/g, ";").trim() || cleanTarget;

        const newEntry = cleanCombo + "|" + cleanTitle + "|" + normKind + "|" + cleanTarget;
        const normNewCombo = cleanCombo.replace(/\s+/g, "").toLowerCase();
        const raw = String(theme.hyprCustomKeybindsStr || "").trim();
        const curEntries = raw ? raw.split(";;").map(s => s.trim()).filter(Boolean) : [];
        const nextEntries = [];
        let replaced = false;
        for (let i = 0; i < curEntries.length; i++) {
            const p = curEntries[i].split("|");
            const existingNorm = String(p[0] || "").replace(/\s+/g, "").toLowerCase();
            if (existingNorm === normNewCombo) {
                if (!replaced) {
                    nextEntries.push(newEntry);
                    replaced = true;
                }
            } else {
                nextEntries.push(curEntries[i]);
            }
        }
        if (!replaced) {
            nextEntries.push(newEntry);
        }

        theme.hyprCustomKeybindsStr = nextEntries.join(";;");
        configSaveTimer.stop();
        hyprSyncTimer.stop();
        saveNimboConfigNow();
        applyHyprlandLiveOnly(false);
        showHyprFeedback("Atajo personalizado guardado: " + cleanCombo);
        return true;
    }

    function removeCustomKeybind(customIndex) {
        const idx = parseInt(customIndex, 10);
        const raw = String(theme.hyprCustomKeybindsStr || "").trim();
        const entries = raw ? raw.split(";;").map(s => s.trim()).filter(Boolean) : [];
        if (isNaN(idx) || idx < 0 || idx >= entries.length) return false;

        const removed = entries[idx];
        const parts = removed.split("|");
        const combo = String(parts[0] || "").trim();
        const unbindSpec = hyprUnbindSpecFromCombo(combo);

        entries.splice(idx, 1);
        theme.hyprCustomKeybindsStr = entries.join(";;");

        if (unbindSpec.length > 0) {
            Quickshell.execDetached([
                "sh", "-c",
                "hyprctl keyword unbind \"$1\" >/dev/null 2>&1 || true",
                "sh",
                unbindSpec
            ]);
        }

        configSaveTimer.stop();
        hyprSyncTimer.stop();
        saveNimboConfigNow();
        applyHyprlandLiveOnly(false);
        showHyprFeedback("Atajo personalizado eliminado" + (combo ? (": " + combo) : ""));
        return true;
    }

    readonly property int hyprMonitorScalePct: {
        const rawScale = theme ? theme.hyprMonitorScale : "1";
        const n = parseFloat(String(rawScale || "1").replace(/[^0-9.]/g, "")) || 1.0;
        return Math.max(50, Math.min(300, Math.round(n * 100)));
    }

    function setHyprMonitorScalePct(pctVal) {
        const parsed = parseFloat(String(pctVal !== undefined && pctVal !== null ? pctVal : "100").replace(/[^0-9.]/g, ""));
        if (isNaN(parsed)) return;
        const clamped = Math.max(50, Math.min(300, Math.round(parsed)));
        const num = clamped / 100.0;
        const formatted = num.toFixed(2).replace(/\.00$/, "").replace(/(\.[1-9])0$/, "$1");
        theme.hyprMonitorScale = formatted;
    }

    function stepHyprMonitorScalePct(deltaPct) {
        setHyprMonitorScalePct(hyprMonitorScalePct + (parseInt(deltaPct, 10) || 0));
    }

    function buildHyprConfigLuaBody(includeMonitors) {
        const wantMonitors = (includeMonitors === undefined) ? true : Boolean(includeMonitors);
        const rawAccent = String(theme.accent || "#DBA453").replace(/^#/, "").trim().toLowerCase();
        const rawBorder = String(theme.borderSubtle || "#303940").replace(/^#/, "").trim().toLowerCase();
        const activeHex = /^[0-9a-fA-F]{6}$/.test(rawAccent) ? rawAccent : "dba453";
        const inactiveHex = /^[0-9a-fA-F]{6}$/.test(rawBorder) ? rawBorder : "303940";

        const layoutStr = (theme.hyprLayout === "master" || theme.hyprLayout === "scrolling") ? theme.hyprLayout : "dwindle";
        const gIn = Math.max(0, Math.min(60, Math.round(theme.hyprGapsIn)));
        const gOut = Math.max(0, Math.min(100, Math.round(theme.hyprGapsOut)));
        const gWs = Math.max(0, Math.min(80, Math.round(theme.hyprGapsWorkspaces)));
        const bSize = Math.max(0, Math.min(12, Math.round(theme.hyprBorderSize)));
        const grabArea = Math.max(0, Math.min(50, Math.round(theme.hyprExtendBorderGrabArea)));
        const snWinGap = Math.max(0, Math.min(50, Math.round(theme.hyprSnapWindowGap)));
        const snMonGap = Math.max(0, Math.min(50, Math.round(theme.hyprSnapMonitorGap)));
        const specScale = (Math.max(50, Math.min(100, Math.round(theme.hyprSpecialScalePct))) / 100.0).toFixed(2);
        const splitMult = (Math.max(50, Math.min(200, Math.round(theme.hyprSplitWidthMultiplierPct))) / 100.0).toFixed(2);
        const fSplit = Math.max(0, Math.min(2, Math.round(theme.hyprForceSplit)));
        const mFact = (Math.max(25, Math.min(85, Math.round(theme.hyprMasterMfactPct))) / 100.0).toFixed(2);
        const mOrient = (["left", "right", "top", "bottom", "center"].indexOf(theme.hyprMasterOrientation) !== -1) ? theme.hyprMasterOrientation : "left";
        const scrWidth = (Math.max(30, Math.min(100, Math.round(theme.hyprScrollingColWidthPct))) / 100.0).toFixed(2);
        const scrDir = (["right", "left", "down", "up"].indexOf(theme.hyprScrollingDirection) !== -1) ? theme.hyprScrollingDirection : "right";

        const roundPx = Math.max(0, Math.min(48, Math.round(theme.windowRadius)));
        const roundPow = (Math.max(10, Math.min(50, Math.round(theme.hyprRoundingPower10))) / 10.0).toFixed(1);
        const actOp = (Math.max(40, Math.min(100, Math.round(theme.hyprActiveOpacityPct))) / 100.0).toFixed(2);
        const inactOp = (Math.max(30, Math.min(100, Math.round(theme.hyprInactiveOpacityPct))) / 100.0).toFixed(2);
        const dimStr = (Math.max(0, Math.min(80, Math.round(theme.hyprDimStrengthPct))) / 100.0).toFixed(2);
        const dimSpec = (Math.max(0, Math.min(80, Math.round(theme.hyprDimSpecialPct))) / 100.0).toFixed(2);
        const bSizeBlur = Math.max(1, Math.min(24, Math.round(theme.hyprBlurSize)));
        const bPasses = Math.max(1, Math.min(8, Math.round(theme.hyprBlurPasses)));
        const bNoise = (Math.max(0, Math.min(50, Math.round(theme.hyprBlurNoisePct))) / 1000.0).toFixed(4);
        const bContrast = (Math.max(50, Math.min(200, Math.round(theme.hyprBlurContrastPct))) / 100.0).toFixed(2);
        const bBright = (Math.max(50, Math.min(200, Math.round(theme.hyprBlurBrightnessPct))) / 100.0).toFixed(2);
        const bVib = (Math.max(0, Math.min(100, Math.round(theme.hyprBlurVibrancyPct))) / 100.0).toFixed(2);
        const shRange = Math.max(0, Math.min(80, Math.round(theme.hyprShadowRange)));
        const shPower = Math.max(1, Math.min(4, Math.round(theme.hyprShadowRenderPower)));
        const shScale = (Math.max(50, Math.min(100, Math.round(theme.hyprShadowScalePct))) / 100.0).toFixed(2);

        let mult = 1.0;
        if (theme.hyprAnimSpeedPreset === "instant") mult = 0.25;
        else if (theme.hyprAnimSpeedPreset === "snappy") mult = 0.65;
        else if (theme.hyprAnimSpeedPreset === "smooth") mult = 1.45;

        const winStyle = (["popin 80%", "popin 60%", "slide", "gnomed"].indexOf(theme.hyprWindowsAnimStyle) !== -1) ? theme.hyprWindowsAnimStyle : "popin 80%";
        const wsStyle = (["slide", "slidevert", "slidefade 20%", "fade"].indexOf(theme.hyprWorkspaceAnimStyle) !== -1) ? theme.hyprWorkspaceAnimStyle : "slide";
        const spStyle = (["slidevert", "slide", "slidefadevert 20%", "fade"].indexOf(theme.hyprSpecialAnimStyle) !== -1) ? theme.hyprSpecialAnimStyle : "slidevert";

        const sens = (Math.max(-100, Math.min(100, Math.round(theme.hyprMouseSensitivityPct))) / 100.0).toFixed(2);
        const accel = theme.hyprMouseAccelProfile === "adaptive" ? "adaptive" : "flat";
        const fMouse = Math.max(0, Math.min(3, Math.round(theme.hyprFollowMouse)));
        const repRate = Math.max(10, Math.min(120, Math.round(theme.hyprKbRepeatRate)));
        const repDelay = Math.max(100, Math.min(1000, Math.round(theme.hyprKbRepeatDelay)));
        const tpFactor = (Math.max(10, Math.min(250, Math.round(theme.hyprTouchpadScrollFactorPct))) / 100.0).toFixed(2);
        const swFingers = Math.max(3, Math.min(5, Math.round(theme.hyprSwipeFingers)));
        const swDist = Math.max(100, Math.min(600, Math.round(theme.hyprSwipeDistance)));

        const curTimeout = Math.max(0, Math.min(30, Math.round(theme.hyprCursorTimeout)));
        const curZoom = (Math.max(100, Math.min(400, Math.round(theme.hyprCursorZoomPct))) / 100.0).toFixed(2);

        const gbHeight = Math.max(10, Math.min(32, Math.round(theme.hyprGroupbarHeight)));
        const gbFont = Math.max(8, Math.min(18, Math.round(theme.hyprGroupbarFontSize)));

        const vrrMode = Math.max(0, Math.min(2, Math.round(theme.hyprVrr)));
        const dsMode = Math.max(0, Math.min(2, Math.round(theme.hyprDirectScanout)));
        const wsCenterInt = Math.max(0, Math.min(1, Math.round(theme.hyprWorkspaceCenterOn)));

        const monScaleRaw = parseFloat(String(theme.hyprMonitorScale || "1").replace(/[^0-9.]/g, "")) || 1.0;
        const monScaleNum = Number(Math.max(0.5, Math.min(3.0, monScaleRaw)).toFixed(4));
        const monModeStr = theme.escapeLuaString(theme.hyprMonitorMode || "preferred");
        const monTransformInt = Math.max(0, Math.min(7, Math.round(theme.hyprMonitorTransform || 0)));

        const p1x = (theme.hyprBezierP1XPct / 100.0).toFixed(2);
        const p1y = (theme.hyprBezierP1YPct / 100.0).toFixed(2);
        const p2x = (theme.hyprBezierP2XPct / 100.0).toFixed(2);
        const p2y = (theme.hyprBezierP2YPct / 100.0).toFixed(2);
        const activeCurve = theme.escapeLuaString(theme.hyprBezierPreset || "emphasizedDecel");

        const customLua = buildCustomOverridesLuaFragment();

        const monList = theme.hyprMonitorsList || [];
        let extraMonLua = "";
        for (let mi = 0; mi < monList.length; mi++) {
            const mn = monList[mi] && monList[mi].name ? theme.escapeLuaString(String(monList[mi].name)) : "";
            if (mn) {
                extraMonLua += "    hl.monitor({ output = '" + mn + "', mode = '" + monModeStr + "', position = 'auto', scale = " + monScaleNum + ", transform = " + monTransformInt + " })\n";
            }
        }

        const monitorPreamble = wantMonitors
            ? ("pcall(function()\n" +
               "    hl.config({\n" +
               "        debug = { vfr = " + (theme.hyprVfr ? "true" : "false") + ", disable_scale_checks = true },\n" +
               "        misc = { disable_scale_notification = true },\n" +
               "    })\n" +
               "    hl.monitor({ output = '', mode = '" + monModeStr + "', position = 'auto', scale = " + monScaleNum + ", transform = " + monTransformInt + " })\n" +
               "    if hl.get_active_monitor then\n" +
               "        local am = hl.get_active_monitor()\n" +
               "        if am and am.name and am.name ~= '' then\n" +
               "            hl.monitor({ output = am.name, mode = '" + monModeStr + "', position = 'auto', scale = " + monScaleNum + ", transform = " + monTransformInt + " })\n" +
               "        end\n" +
               "    end\n" +
               extraMonLua +
               "end)\n\n")
            : "";

        return monitorPreamble +
            "hl.config({\n" +
            "    general = {\n" +
            "        layout = '" + layoutStr + "',\n" +
            "        gaps_in = " + gIn + ",\n" +
            "        gaps_out = " + gOut + ",\n" +
            "        gaps_workspaces = " + gWs + ",\n" +
            "        border_size = " + bSize + ",\n" +
            "        resize_on_border = " + (theme.hyprResizeOnBorder ? "true" : "false") + ",\n" +
            "        extend_border_grab_area = " + grabArea + ",\n" +
            "        hover_icon_on_border = " + (theme.hyprHoverIconOnBorder ? "true" : "false") + ",\n" +
            "        allow_tearing = " + (theme.hyprAllowTearing ? "true" : "false") + ",\n" +
            "        no_focus_fallback = " + (theme.hyprNoFocusFallback ? "true" : "false") + ",\n" +
            "        col = {\n" +
            "            active_border = 'rgba(" + activeHex + "e6)',\n" +
            "            inactive_border = 'rgba(" + inactiveHex + "aa)',\n" +
            "        },\n" +
            "        snap = {\n" +
            "            enabled = " + (theme.hyprSnapEnabled ? "true" : "false") + ",\n" +
            "            window_gap = " + snWinGap + ",\n" +
            "            monitor_gap = " + snMonGap + ",\n" +
            "            border_overlap = " + (theme.hyprSnapBorderOverlap ? "true" : "false") + ",\n" +
            "        },\n" +
            "    },\n" +
            "    dwindle = {\n" +
            "        preserve_split = " + (theme.hyprPreserveSplit ? "true" : "false") + ",\n" +
            "        smart_split = " + (theme.hyprSmartSplit ? "true" : "false") + ",\n" +
            "        smart_resizing = " + (theme.hyprSmartResizing ? "true" : "false") + ",\n" +
            "        force_split = " + fSplit + ",\n" +
            "        special_scale_factor = " + specScale + ",\n" +
            "        split_width_multiplier = " + splitMult + ",\n" +
            "    },\n" +
            "    master = {\n" +
            "        mfact = " + mFact + ",\n" +
            "        orientation = '" + mOrient + "',\n" +
            "        smart_resizing = " + (theme.hyprMasterSmartResizing ? "true" : "false") + ",\n" +
            "        drop_at_cursor = " + (theme.hyprMasterDropAtCursor ? "true" : "false") + ",\n" +
            "        special_scale_factor = " + specScale + ",\n" +
            "    },\n" +
            "    scrolling = {\n" +
            "        column_width = " + scrWidth + ",\n" +
            "        direction = '" + scrDir + "',\n" +
            "        fullscreen_on_one_column = " + (theme.hyprScrollingFullscreenOne ? "true" : "false") + ",\n" +
            "        follow_focus = " + (theme.hyprScrollingFollowFocus ? "true" : "false") + ",\n" +
            "    },\n" +
            "    decoration = {\n" +
            "        rounding = " + roundPx + ",\n" +
            "        rounding_power = " + roundPow + ",\n" +
            "        active_opacity = " + actOp + ",\n" +
            "        inactive_opacity = " + inactOp + ",\n" +
            "        dim_inactive = " + (theme.hyprDimInactive ? "true" : "false") + ",\n" +
            "        dim_strength = " + dimStr + ",\n" +
            "        dim_special = " + dimSpec + ",\n" +
            "        blur = {\n" +
            "            enabled = " + (theme.hyprBlurEnabled ? "true" : "false") + ",\n" +
            "            size = " + bSizeBlur + ",\n" +
            "            passes = " + bPasses + ",\n" +
            "            xray = " + (theme.hyprBlurXray ? "true" : "false") + ",\n" +
            "            special = " + (theme.hyprBlurSpecial ? "true" : "false") + ",\n" +
            "            popups = " + (theme.hyprBlurPopups ? "true" : "false") + ",\n" +
            "            new_optimizations = " + (theme.hyprBlurNewOptimizations ? "true" : "false") + ",\n" +
            "            ignore_opacity = " + (theme.hyprBlurIgnoreOpacity ? "true" : "false") + ",\n" +
            "            noise = " + bNoise + ",\n" +
            "            contrast = " + bContrast + ",\n" +
            "            brightness = " + bBright + ",\n" +
            "            vibrancy = " + bVib + ",\n" +
            "        },\n" +
            "        shadow = {\n" +
            "            enabled = " + (theme.hyprShadowEnabled ? "true" : "false") + ",\n" +
            "            range = " + shRange + ",\n" +
            "            render_power = " + shPower + ",\n" +
            "            scale = " + shScale + ",\n" +
            "            sharp = " + (theme.hyprShadowSharp ? "true" : "false") + ",\n" +
            "        },\n" +
            "    },\n" +
            "    animations = {\n" +
            "        enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ",\n" +
            "        workspace_wraparound = " + (theme.hyprWorkspaceWraparound ? "true" : "false") + ",\n" +
            "    },\n" +
            "    input = {\n" +
            "        kb_layout = '" + theme.escapeLuaString(theme.kbLayoutString || "latam") + "',\n" +
            "        kb_variant = '" + theme.escapeLuaString(theme.kbVariantString || "") + "',\n" +
            "        numlock_by_default = " + (theme.hyprNumlockByDefault ? "true" : "false") + ",\n" +
            "        repeat_delay = " + repDelay + ",\n" +
            "        repeat_rate = " + repRate + ",\n" +
            "        follow_mouse = " + fMouse + ",\n" +
            "        mouse_refocus = " + (theme.hyprMouseRefocus ? "true" : "false") + ",\n" +
            "        float_switch_override_focus = " + Math.max(0, Math.min(2, Math.round(theme.hyprFloatSwitchOverride))) + ",\n" +
            "        sensitivity = " + sens + ",\n" +
            "        accel_profile = '" + accel + "',\n" +
            "        force_no_accel = " + (theme.hyprForceNoAccel ? "true" : "false") + ",\n" +
            "        left_handed = " + (theme.hyprLeftHanded ? "true" : "false") + ",\n" +
            "        natural_scroll = " + (theme.hyprMouseNaturalScroll ? "true" : "false") + ",\n" +
            "        touchpad = {\n" +
            "            natural_scroll = " + (theme.hyprTouchpadNaturalScroll ? "true" : "false") + ",\n" +
            "            disable_while_typing = " + (theme.hyprTouchpadDisableWhileTyping ? "true" : "false") + ",\n" +
            "            tap_to_click = " + (theme.hyprTouchpadTapToClick ? "true" : "false") + ",\n" +
            "            tap_and_drag = " + (theme.hyprTouchpadTapAndDrag ? "true" : "false") + ",\n" +
            "            drag_lock = " + (theme.hyprTouchpadDragLock ? "1" : "0") + ",\n" +
            "            clickfinger_behavior = " + (theme.hyprTouchpadClickfinger ? "true" : "false") + ",\n" +
            "            scroll_factor = " + tpFactor + ",\n" +
            "        },\n" +
            "    },\n" +
            "    gestures = {\n" +
            "        workspace_swipe_distance = " + swDist + ",\n" +
            "        workspace_swipe_invert = " + (theme.hyprSwipeInvert ? "true" : "false") + ",\n" +
            "        workspace_swipe_forever = " + (theme.hyprSwipeForever ? "true" : "false") + ",\n" +
            "    },\n" +
            "    cursor = {\n" +
            "        inactive_timeout = " + curTimeout + ",\n" +
            "        hide_on_key_press = " + (theme.hyprCursorHideOnKey ? "true" : "false") + ",\n" +
            "        no_warps = " + (!theme.hyprCursorWarpOnWs ? "true" : "false") + ",\n" +
            "        no_hardware_cursors = " + (theme.hyprCursorNoHardware ? "1" : "2") + ",\n" +
            "        zoom_factor = " + curZoom + ",\n" +
            "    },\n" +
            "    group = {\n" +
            "        auto_group = " + (theme.hyprGroupAuto ? "true" : "false") + ",\n" +
            "        col = {\n" +
            "            border_active = 'rgba(" + activeHex + "e6)',\n" +
            "            border_inactive = 'rgba(" + inactiveHex + "aa)',\n" +
            "        },\n" +
            "        groupbar = {\n" +
            "            enabled = " + (theme.hyprGroupbarEnabled ? "true" : "false") + ",\n" +
            "            height = " + gbHeight + ",\n" +
            "            font_size = " + gbFont + ",\n" +
            "            gradients = " + (theme.hyprGroupbarGradients ? "true" : "false") + ",\n" +
            "            render_titles = " + (theme.hyprGroupbarTitles ? "true" : "false") + ",\n" +
            "        },\n" +
            "    },\n" +
            "    render = {\n" +
            "        direct_scanout = " + dsMode + ",\n" +
            "    },\n" +
            "    xwayland = {\n" +
            "        force_zero_scaling = " + (theme.hyprXwaylandZeroScaling ? "true" : "false") + ",\n" +
            "        use_nearest_neighbor = " + (theme.hyprXwaylandNearest ? "true" : "false") + ",\n" +
            "    },\n" +
            "    misc = {\n" +
            "        vrr = " + vrrMode + ",\n" +
            "        disable_hyprland_logo = " + (theme.hyprDisableHyprlandLogo ? "true" : "false") + ",\n" +
            "        disable_scale_notification = true,\n" +
            "        animate_manual_resizes = " + (theme.hyprAnimateManualResizes ? "true" : "false") + ",\n" +
            "        animate_mouse_windowdragging = " + (theme.hyprAnimateMouseDragging ? "true" : "false") + ",\n" +
            "        focus_on_activate = " + (theme.hyprFocusOnActivate ? "true" : "false") + ",\n" +
            "        middle_click_paste = " + (theme.hyprMiddleClickPaste ? "true" : "false") + ",\n" +
            "        mouse_move_enables_dpms = " + (theme.hyprMouseMoveDpms ? "true" : "false") + ",\n" +
            "        key_press_enables_dpms = " + (theme.hyprKeyPressDpms ? "true" : "false") + ",\n" +
            "        enable_swallow = " + (theme.hyprEnableSwallow ? "true" : "false") + ",\n" +
            "        close_special_on_empty = " + (theme.hyprCloseSpecialOnEmpty ? "true" : "false") + ",\n" +
            "    },\n" +
            "    debug = {\n" +
            "        vfr = " + (theme.hyprVfr ? "true" : "false") + ",\n" +
            "        disable_scale_checks = true,\n" +
            "    },\n" +
            "    binds = {\n" +
            "        allow_workspace_cycles = " + (theme.hyprAllowWorkspaceCycles ? "true" : "false") + ",\n" +
            "        workspace_center_on = " + wsCenterInt + ",\n" +
            "        workspace_back_and_forth = " + (theme.hyprBackAndForth ? "true" : "false") + ",\n" +
            "        pass_mouse_when_bound = " + (theme.hyprPassMouseWhenBound ? "true" : "false") + ",\n" +
            "    },\n" +
            "})\n\n" +
            "pcall(function()\n" +
            "    hl.curve('emphasizedDecel', { type = 'bezier', points = { { 0.05, 0.70 }, { 0.10, 1.00 } } })\n" +
            "    hl.curve('emphasizedAccel', { type = 'bezier', points = { { 0.30, 0.00 }, { 0.80, 0.15 } } })\n" +
            "    hl.curve('standard', { type = 'bezier', points = { { 0.20, 0.00 }, { 0.00, 1.00 } } })\n" +
            "    hl.curve('specialWorkSwitch', { type = 'bezier', points = { { 0.05, 0.70 }, { 0.10, 1.00 } } })\n" +
            "    hl.curve('menu_decel', { type = 'bezier', points = { { 0.10, 1.00 }, { 0.00, 1.00 } } })\n" +
            "    hl.curve('menu_accel', { type = 'bezier', points = { { 0.52, 0.03 }, { 0.72, 0.08 } } })\n" +
            "    hl.curve('overshoot', { type = 'bezier', points = { { 0.05, 0.90 }, { 0.10, 1.10 } } })\n" +
            "    hl.curve('funnyJump', { type = 'bezier', points = { { 1.00, -0.36 }, { 0.00, 1.39 } } })\n" +
            "    hl.curve('smoothOut', { type = 'bezier', points = { { 0.36, 0.00 }, { 0.66, -0.56 } } })\n" +
            "    hl.curve('nimboCustom', { type = 'bezier', points = { { " + p1x + ", " + p1y + " }, { " + p2x + ", " + p2y + " } } })\n" +
            "    hl.animation({ leaf = 'windowsIn', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (3.0 * mult).toFixed(2) + ", bezier = '" + activeCurve + "', style = '" + winStyle + "' })\n" +
            "    hl.animation({ leaf = 'windowsOut', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.0 * mult).toFixed(2) + ", bezier = 'emphasizedAccel', style = 'popin 90%' })\n" +
            "    hl.animation({ leaf = 'windowsMove', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (3.0 * mult).toFixed(2) + ", bezier = '" + activeCurve + "', style = 'slide' })\n" +
            "    hl.animation({ leaf = 'border', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (8.0 * mult).toFixed(2) + ", bezier = 'standard' })\n" +
            "    hl.animation({ leaf = 'layersIn', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.7 * mult).toFixed(2) + ", bezier = '" + activeCurve + "', style = 'popin 93%' })\n" +
            "    hl.animation({ leaf = 'layersOut', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.2 * mult).toFixed(2) + ", bezier = 'emphasizedAccel', style = 'popin 94%' })\n" +
            "    hl.animation({ leaf = 'fadeLayersIn', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (0.5 * mult).toFixed(2) + ", bezier = 'standard' })\n" +
            "    hl.animation({ leaf = 'fadeLayersOut', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.5 * mult).toFixed(2) + ", bezier = 'emphasizedAccel' })\n" +
            "    hl.animation({ leaf = 'workspaces', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (6.5 * mult).toFixed(2) + ", bezier = '" + activeCurve + "', style = '" + wsStyle + "' })\n" +
            "    hl.animation({ leaf = 'specialWorkspaceIn', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.8 * mult).toFixed(2) + ", bezier = 'specialWorkSwitch', style = '" + spStyle + "' })\n" +
            "    hl.animation({ leaf = 'specialWorkspaceOut', enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (1.4 * mult).toFixed(2) + ", bezier = 'emphasizedAccel', style = '" + spStyle + "' })\n" +
            "end)\n\n" +
            "pcall(function()\n" +
            "    hl.window_rule({\n" +
            "        name = 'default-opacity',\n" +
            "        match = { fullscreen = false },\n" +
            "        opacity = tostring(" + actOp + ") .. ' ' .. tostring(" + inactOp + "),\n" +
            "    })\n" +
            "    hl.window_rule({\n" +
            "        name = 'opaque-windows',\n" +
            "        match = { tag = 'opaque*' },\n" +
            "        opaque = " + ((theme.hyprActiveOpacityPct >= 100 && theme.hyprInactiveOpacityPct >= 100) ? "true" : "false") + ",\n" +
            "    })\n" +
            "    hl.workspace_rule({ workspace = 'w[tv1]s[false]', gaps_out = " + Math.max(gOut, 10) + " })\n" +
            "    hl.workspace_rule({ workspace = 'f[1]s[false]', gaps_out = " + Math.max(gOut, 10) + " })\n" +
            "end)" +
            (customLua ? ("\n\n" + customLua) : "");
    }

    function applyHyprlandLiveOnly(forceMonitors) {
        const useMons = Boolean(forceMonitors || theme._dirtyMonitorRuntime);
        theme._dirtyMonitorRuntime = false;
        const luaBody = buildHyprConfigLuaBody(useMons);
        const cSize = Math.max(16, Math.min(48, Math.round(theme.hyprCursorSize)));
        const cTheme = String(theme.hyprCursorTheme || "Bibata-Modern-Ice").replace(/[\0\r\n"]/g, "");
        Quickshell.execDetached([
            "sh", "-c",
            "hyprctl eval \"$1\" >/dev/null 2>&1; hyprctl dismissnotify >/dev/null 2>&1; hyprctl setcursor \"$2\" \"$3\" >/dev/null 2>&1 || true",
            "sh",
            luaBody,
            cTheme,
            String(cSize)
        ]);
    }

    readonly property string _preserveNimboUserLuaCmd:
        "if [ -f \"$HYPR_USER\" ]; then " +
        "  USER_BLOCK=$(awk '/^[[:space:]]*-- <<< NIMBO:USER:START >>>[[:space:]]*$/{f=1} f{print} /^[[:space:]]*-- <<< NIMBO:USER:END >>>[[:space:]]*$/ && f{f=0}' \"$HYPR_USER\" 2>/dev/null || true); " +
        "  if [ -n \"$USER_BLOCK\" ]; then printf '\\n%s\\n' \"$USER_BLOCK\" >> \"$HYPR_TMP\"; fi; " +
        "fi && "

    function syncHyprlandRuntimeNow() {
        theme._dirtyMonitorRuntime = false;
        const luaBody = buildHyprConfigLuaBody(true);
        const hyprUserLua = "-- Generado automáticamente por Nimbo Shell · Persistente al recargar Hyprland\n" + luaBody + "\n";
        const cSize = Math.max(16, Math.min(48, Math.round(theme.hyprCursorSize)));
        const cTheme = String(theme.hyprCursorTheme || "Bibata-Modern-Ice").replace(/[\0\r\n"]/g, "");
        Quickshell.execDetached([
            "sh", "-c",
            "NIMBO_DIR=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo\" && " +
            "mkdir -p \"$NIMBO_DIR\" && " +
            "HYPR_USER=\"$NIMBO_DIR/hypr-user.lua\" && " +
            "HYPR_TMP=\"${HYPR_USER}.tmp.$$\" && " +
            "printf '%s' \"$4\" > \"$HYPR_TMP\" && " +
            _preserveNimboUserLuaCmd +
            "mv -f \"$HYPR_TMP\" \"$HYPR_USER\" && " +
            "hyprctl eval \"$1\" >/dev/null 2>&1; hyprctl dismissnotify >/dev/null 2>&1; hyprctl setcursor \"$2\" \"$3\" >/dev/null 2>&1 || true",
            "sh",
            luaBody,
            cTheme,
            String(cSize),
            hyprUserLua
        ]);
    }

    function applyHyprMonitorScaleNow() {
        commitAllSettingsNow();
    }

    property var hyprMonitorsTimer: Timer {
        interval: 350
        repeat: false
        onTriggered: svc.refreshHyprMonitors()
    }

    property var hyprMonitorsProc: Process {
        command: ["sh", "-c", "hyprctl monitors -j 2>/dev/null || echo '[]'"]
        running: false
        property string rawJson: ""
        onStarted: rawJson = ""
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.hyprMonitorsProc.rawJson += chunk; }
        }
        onExited: {
            if (!svc.theme) return;
            try {
                const arr = JSON.parse(svc.hyprMonitorsProc.rawJson.trim() || "[]");
                if (Array.isArray(arr)) {
                    const mapped = [];
                    for (let i = 0; i < arr.length; i++) {
                        const m = arr[i];
                        if (!m) continue;
                        mapped.push({
                            name: String(m.name || "Monitor"),
                            description: String(m.description || m.make || ""),
                            width: Number(m.width) || 1920,
                            height: Number(m.height) || 1080,
                            refreshRate: Number(m.refreshRate || 60).toFixed(0),
                            scale: Number(m.scale || 1).toFixed(2).replace(/\.00$/, ""),
                            transform: Number(m.transform || 0),
                            vrr: Boolean(m.vrr),
                            focused: Boolean(m.focused),
                            availableModes: Array.isArray(m.availableModes) ? m.availableModes.slice(0, 8) : []
                        });
                    }
                    svc.theme.hyprMonitorsList = mapped;
                }
            } catch (e) {}
        }
    }

    function refreshHyprMonitors() {
        hyprMonitorsProc.running = false;
        hyprMonitorsProc.running = true;
    }

    property var hyprAllOptionsProc: Process {
        command: ["sh", "-c", "hyprctl descriptions 2>/dev/null || echo '[]'"]
        running: false
        property string rawJson: ""
        onStarted: {
            rawJson = "";
            if (!svc.theme) return;
            svc.theme.hyprAllOptionsLoading = true;
        }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.hyprAllOptionsProc.rawJson += chunk; }
        }
        onExited: {
            if (!svc.theme) return;
            svc.theme.hyprAllOptionsLoading = false;
            try {
                const arr = JSON.parse(svc.hyprAllOptionsProc.rawJson.trim() || "[]");
                if (Array.isArray(arr)) {
                    const customMap = {};
                    const pairs = (svc.theme.hyprCustomOverridesStr || "").split(";;");
                    for (let p = 0; p < pairs.length; p++) {
                        const item = pairs[p].trim();
                        if (!item) continue;
                        const eq = item.indexOf("=");
                        if (eq !== -1) {
                            customMap[item.slice(0, eq).trim()] = item.slice(eq + 1).trim();
                        }
                    }

                    const out = [];
                    for (let i = 0; i < arr.length; i++) {
                        const o = arr[i];
                        if (!o || !o.name) continue;
                        const nm = String(o.name);
                        const cat = nm.indexOf(":") !== -1 ? nm.split(":")[0] : "general";
                        const curRaw = (customMap[nm] !== undefined) ? customMap[nm] : String(o.current !== undefined ? o.current : "");
                        const defRaw = String(o.default !== undefined ? o.default : "");
                        const isBool = (defRaw === "true" || defRaw === "false" || curRaw === "true" || curRaw === "false");
                        const hasMinMax = (o.min !== undefined && o.max !== undefined);
                        out.push({
                            name: nm,
                            category: cat,
                            description: String(o.description || ""),
                            desc: String(o.description || ""),
                            current: curRaw,
                            value: curRaw,
                            defaultVal: defRaw,
                            isBool: isBool,
                            hasRange: hasMinMax,
                            type: isBool ? "CONFIG_OPTION_BOOL" : (hasMinMax ? "CONFIG_OPTION_INT" : "CONFIG_OPTION_VALUE"),
                            minVal: hasMinMax ? Number(o.min) : 0,
                            maxVal: hasMinMax ? Number(o.max) : 100,
                            modified: customMap[nm] !== undefined
                        });
                    }
                    svc.theme.hyprAllOptionsList = out;
                }
            } catch (e) {}
        }
    }

    function refreshAllHyprOptions() {
        hyprAllOptionsProc.running = false;
        hyprAllOptionsProc.running = true;
    }

    function refreshHyprAllOptions() {
        refreshAllHyprOptions();
    }

    function reloadHyprlandNow() {
        commitAllSettingsNow();
        showHyprFeedback("Recargando Hyprland y aplicando configuración completa...");
        const luaBody = buildHyprConfigLuaBody();
        Quickshell.execDetached([
            "sh", "-c",
            "hyprctl reload >/dev/null 2>&1; sleep 0.15; hyprctl eval \"$1\" >/dev/null 2>&1; true",
            "--",
            luaBody
        ]);
        hyprMonitorsTimer.restart();
    }

    function resetHyprlandDefaults() {
        theme.hyprLayout = "dwindle";
        theme.hyprGapsIn = 10;
        theme.hyprGapsOut = 20;
        theme.hyprGapsWorkspaces = 20;
        theme.hyprBorderSize = 2;
        theme.hyprResizeOnBorder = true;
        theme.hyprExtendBorderGrabArea = 16;
        theme.hyprHoverIconOnBorder = true;
        theme.hyprAllowTearing = false;
        theme.hyprNoFocusFallback = false;
        theme.hyprSnapEnabled = true;
        theme.hyprSnapWindowGap = 10;
        theme.hyprSnapMonitorGap = 10;
        theme.hyprSnapBorderOverlap = false;
        theme.hyprPreserveSplit = true;
        theme.hyprSmartSplit = false;
        theme.hyprSmartResizing = true;
        theme.hyprForceSplit = 0;
        theme.hyprPseudotile = false;
        theme.hyprSpecialScalePct = 85;
        theme.hyprMasterMfactPct = 55;
        theme.hyprMasterOrientation = "left";
        theme.hyprMasterSmartResizing = true;
        theme.hyprMasterDropAtCursor = true;
        theme.hyprScrollingColWidthPct = 50;
        theme.hyprScrollingDirection = "right";
        theme.hyprScrollingFullscreenOne = true;
        theme.hyprScrollingFollowFocus = true;
        theme.windowRadius = 25;
        theme.hyprRoundingPower10 = 20;
        theme.hyprActiveOpacityPct = 100;
        theme.hyprInactiveOpacityPct = 95;
        theme.hyprDimInactive = false;
        theme.hyprDimStrengthPct = 15;
        theme.hyprDimSpecialPct = 20;
        theme.hyprBlurEnabled = true;
        theme.hyprBlurSize = 8;
        theme.hyprBlurPasses = 2;
        theme.hyprBlurXray = false;
        theme.hyprBlurSpecial = false;
        theme.hyprBlurPopups = true;
        theme.hyprBlurIgnoreOpacity = true;
        theme.hyprBlurNewOptimizations = true;
        theme.hyprBlurNoisePct = 2;
        theme.hyprBlurContrastPct = 100;
        theme.hyprBlurBrightnessPct = 100;
        theme.hyprBlurVibrancyPct = 17;
        theme.hyprShadowEnabled = true;
        theme.hyprShadowRange = 20;
        theme.hyprShadowRenderPower = 3;
        theme.hyprShadowScalePct = 100;
        theme.hyprShadowIgnoreWindow = true;
        theme.hyprAnimationsEnabled = true;
        theme.hyprAnimSpeedPreset = "balanced";
        theme.hyprWindowsAnimStyle = "popin 80%";
        theme.hyprWorkspaceAnimStyle = "slide";
        theme.hyprSpecialAnimStyle = "slidevert";
        theme.hyprWorkspaceWraparound = false;
        theme.hyprFollowMouse = 1;
        theme.hyprMouseRefocus = true;
        theme.hyprFloatSwitchOverride = 1;
        theme.hyprMouseSensitivityPct = 0;
        theme.hyprMouseAccelProfile = "flat";
        theme.hyprForceNoAccel = false;
        theme.hyprLeftHanded = false;
        theme.hyprMouseNaturalScroll = false;
        theme.hyprKbRepeatRate = 35;
        theme.hyprKbRepeatDelay = 250;
        theme.hyprNumlockByDefault = true;
        theme.hyprTouchpadNaturalScroll = true;
        theme.hyprTouchpadDisableWhileTyping = true;
        theme.hyprTouchpadTapToClick = true;
        theme.hyprTouchpadTapAndDrag = true;
        theme.hyprTouchpadClickfinger = false;
        theme.hyprTouchpadScrollFactorPct = 30;
        theme.hyprSwipeFingers = 4;
        theme.hyprSwipeDistance = 300;
        theme.hyprSwipeInvert = true;
        theme.hyprSwipeForever = true;
        theme.hyprCursorSize = 24;
        theme.hyprCursorTimeout = 0;
        theme.hyprCursorHideOnKey = false;
        theme.hyprCursorWarpOnWs = false;
        theme.hyprCursorZoomPct = 100;
        theme.hyprGroupbarEnabled = true;
        theme.hyprGroupbarHeight = 16;
        theme.hyprGroupbarFontSize = 10;
        theme.hyprGroupbarGradients = true;
        theme.hyprGroupAuto = true;
        theme.hyprVrr = 1;
        theme.hyprVfr = true;
        theme.hyprDirectScanout = 0;
        theme.hyprXwaylandZeroScaling = true;
        theme.hyprXwaylandNearest = false;
        theme.hyprAnimateManualResizes = false;
        theme.hyprAnimateMouseDragging = false;
        theme.hyprFocusOnActivate = false;
        theme.hyprMiddleClickPaste = false;
        theme.hyprEnableSwallow = false;
        theme.hyprCloseSpecialOnEmpty = true;
        theme.hyprDisableHyprlandLogo = true;
        theme.hyprAllowWorkspaceCycles = true;
        theme.hyprBackAndForth = false;
        theme.hyprPassMouseWhenBound = false;
        theme.hyprMonitorScale = "1";
        theme.hyprMonitorMode = "preferred";
        theme.hyprMonitorTransform = 0;
        theme.hyprCustomOverridesStr = "";
        showHyprFeedback("Valores predeterminados cargados (Pulsa Guardar y Aplicar para confirmar)");
    }

    function openHyprFileInEditor(targetFile) {
        const editorCmd = theme.getDefaultCommand("codigo") || "kitty -e vim";
        const fileMap = {
            "hyprland.lua": "$HOME/.config/hypr/hyprland.lua",
            "variables.lua": "$HOME/.config/hypr/variables.lua",
            "keybinds.lua": "$HOME/.config/hypr/hyprland/keybinds.lua",
            "rules.lua": "$HOME/.config/hypr/hyprland/rules.lua",
            "general.lua": "$HOME/.config/hypr/hyprland/general.lua",
            "decoration.lua": "$HOME/.config/hypr/hyprland/decoration.lua",
            "animations.lua": "$HOME/.config/hypr/hyprland/animations.lua",
            "input.lua": "$HOME/.config/hypr/hyprland/input.lua",
            "group.lua": "$HOME/.config/hypr/hyprland/group.lua",
            "misc.lua": "$HOME/.config/hypr/hyprland/misc.lua",
            "hypr-user.lua": "$HOME/.config/nimbo/hypr-user.lua"
        };
        const relPath = (fileMap[targetFile] || "$HOME/.config/hypr/hyprland.lua").replace(/^\$HOME/, theme.homeDir);
        theme.activeOverlay = "none";
        theme.executeAppCommand(editorCmd, relPath);
    }

    function loadNimboConfig() {
        theme._loadingConfig = true;
        theme.configLoaded = false;
        configSaveTimer.stop();
        hyprSyncTimer.stop();
        theme.refreshDesktopAppsCache();
        theme.refreshKbLocks();
        sessionStateLoadProc.running = false;
        sessionStateLoadProc.running = true;
        configLoadProc.running = false;
        configLoadProc.running = true;
    }

    function scheduleSaveSessionState() {
        if (!theme.sessionLoaded) return;
        sessionSaveTimer.restart();
    }

    property var sessionSaveTimer: Timer {
        interval: 220
        repeat: false
        onTriggered: svc.saveSessionStateNow()
    }

    function saveSessionStateNow() {
        if (!theme.sessionLoaded) return;
        const payload = JSON.stringify({
            scanned_networks: theme.wifiScannedCatalogStr || "",
            recent_emojis: theme.recentEmojisStr || "🔥,✨,❤️,👍,🚀,✅,⚡,🎯",
            pinned: theme.pinnedClipboardStr || "",
            pinned_apps: theme.pinnedAppsStr || "",
            launcher_view_mode: (theme.launcherViewMode === "icons") ? "icons" : "cards",
            launcher_show_inspector: Boolean(theme.launcherShowInspector)
        }, null, 2) + "\n";
        Quickshell.execDetached([
            "sh", "-c",
            "umask 077 && " +
            "STATE_DIR=\"${XDG_STATE_HOME:-$HOME/.local/state}/nimbo\" && " +
            "mkdir -p \"$STATE_DIR\" && " +
            "TARGET=\"$STATE_DIR/session.json\" && " +
            "TMP=\"${TARGET}.tmp.$$\" && " +
            "printf '%s' \"$1\" > \"$TMP\" && " +
            "mv -f \"$TMP\" \"$TARGET\"",
            "sh",
            payload
        ]);
    }

    property var sessionStateLoadProc: Process {
        property string rawOut: ""
        onStarted: {
            rawOut = "";
            if (!svc.theme) return;
            svc.theme.sessionLoaded = false;
        }
        command: [
            "sh", "-c",
            "TARGET=\"${XDG_STATE_HOME:-$HOME/.local/state}/nimbo/session.json\"; " +
            "[ -f \"$TARGET\" ] && cat \"$TARGET\" || printf '{}\\n'"
        ]
        running: true
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { svc.sessionStateLoadProc.rawOut += data; }
        }
        onExited: {
            const raw = (svc.sessionStateLoadProc.rawOut || "").trim();
            svc.sessionStateLoadProc.rawOut = "";
            if (!svc.theme) return;
            if (raw.length > 0) {
                try {
                    const obj = JSON.parse(raw);
                    if (obj && typeof obj === "object") {
                        if (typeof obj.scanned_networks === "string") {
                            svc.theme.wifiScannedCatalogStr = obj.scanned_networks;
                        }
                        if (typeof obj.recent_emojis === "string" && obj.recent_emojis.trim().length > 0) {
                            svc.theme.recentEmojisStr = obj.recent_emojis;
                        }
                        if (typeof obj.pinned === "string") {
                            svc.theme.pinnedClipboardStr = obj.pinned;
                        }
                        if (typeof obj.pinned_apps === "string") {
                            svc.theme.pinnedAppsStr = obj.pinned_apps;
                        }
                        if (obj.launcher_view_mode === "icons" || obj.launcher_view_mode === "cards") {
                            svc.theme.launcherViewMode = obj.launcher_view_mode;
                        }
                        if (typeof obj.launcher_show_inspector === "boolean") {
                            svc.theme.launcherShowInspector = obj.launcher_show_inspector;
                        }
                    }
                } catch (e) {}
            }
            svc.theme.sessionLoaded = true;
        }
    }

    function scheduleSaveConfig() {
        if (!theme.configLoaded || theme._loadingConfig) return;
        if (theme.activeOverlay === "settings") {
            theme.unsavedChangesCount += 1;
        }
        configSaveTimer.restart();
    }

    property var configSaveTimer: Timer {
        interval: 480
        repeat: false
        onTriggered: svc.saveNimboConfigNow()
    }
    readonly property var saveConfigTimer: configSaveTimer

    function saveNimboConfigNow(followupCmd) {
        if (!theme.configLoaded || theme._loadingConfig) return;
        theme.unsavedChangesCount = 0;
        const themeStr = theme.isDark ? "dark" : "light";
        const curAccentHex = String(theme.dynamicColors ? theme.accent : theme.configuredAccentHex).toUpperCase();
        const confText =
            "# =============================================================================\n" +
            "# NIMBO · Configuración Declarativa del Shell + Compositor Hyprland\n" +
            "# Sincronizado entre dots/nimbo/nimbo.conf, ~/.config/nimbo/nimbo.conf y Hyprland\n" +
            "# =============================================================================\n\n" +
            "appearance {\n" +
            "    theme = " + themeStr + "\n" +
            "    dynamic_colors = " + (theme.dynamicColors ? "true" : "false") + "\n" +
            "    color_scheme = " + (theme.colorScheme || "custom") + "\n" +
            "    accent = " + curAccentHex + "\n" +
            "    window_radius = " + theme.windowRadius + "\n" +
            "    wallpaper = " + (theme.activeWallpaperId || "we:4331") + "\n" +
            "    hide_explicit = " + (theme.hideExplicitWallpapers ? "true" : "false") + "\n" +
            "    classic_wallpapers = " + (theme.classicWallpapersStr || "") + "\n" +
            "    explicit_wallpapers = " + (theme.explicitWallpapersStr || "") + "\n" +
            "    fetch_logo = " + (theme.fetchLogoPath || theme.defaultFetchLogoPath) + "\n" +
            "    fastfetch_logo = " + (theme.fastfetchLogoPath || theme.defaultFetchLogoPath) + "\n" +
            "}\n\n" +
            "bar {\n" +
            "    position = " + theme.barPosition + "\n" +
            "    behavior = " + theme.barBehavior + "\n" +
            "    preset = " + theme.barPreset + "\n" +
            "    screen_frame = " + (theme.screenFrameEnabled ? "true" : "false") + "\n" +
            "    screen_frame_thickness = " + theme.screenFrameThickness + "\n" +
            "    island_selector = " + theme.islandSelector + "\n" +
            "    window_dots = " + theme.windowDotsCount + "\n" +
            "    desktop_count = " + theme.desktopCount + "\n" +
            "    auto_create_desktop = " + (theme.autoCreateDesktop ? "true" : "false") + "\n" +
            "    open_app_dots = " + (theme.openAppDots ? "true" : "false") + "\n" +
            "    elevated_bubble = " + (theme.elevatedBubble ? "true" : "false") + "\n" +
            "    clock_24h = " + (theme.clock24h ? "true" : "false") + "\n" +
            "}\n\n" +
            "hyprland {\n" +
            "    layout = " + theme.hyprLayout + "\n" +
            "    gaps_in = " + theme.hyprGapsIn + "\n" +
            "    gaps_out = " + theme.hyprGapsOut + "\n" +
            "    gaps_workspaces = " + theme.hyprGapsWorkspaces + "\n" +
            "    border_size = " + theme.hyprBorderSize + "\n" +
            "    resize_on_border = " + (theme.hyprResizeOnBorder ? "true" : "false") + "\n" +
            "    extend_border_grab_area = " + theme.hyprExtendBorderGrabArea + "\n" +
            "    hover_icon_on_border = " + (theme.hyprHoverIconOnBorder ? "true" : "false") + "\n" +
            "    allow_tearing = " + (theme.hyprAllowTearing ? "true" : "false") + "\n" +
            "    no_focus_fallback = " + (theme.hyprNoFocusFallback ? "true" : "false") + "\n" +
            "    snap_enabled = " + (theme.hyprSnapEnabled ? "true" : "false") + "\n" +
            "    snap_window_gap = " + theme.hyprSnapWindowGap + "\n" +
            "    snap_monitor_gap = " + theme.hyprSnapMonitorGap + "\n" +
            "    snap_border_overlap = " + (theme.hyprSnapBorderOverlap ? "true" : "false") + "\n" +
            "    preserve_split = " + (theme.hyprPreserveSplit ? "true" : "false") + "\n" +
            "    smart_split = " + (theme.hyprSmartSplit ? "true" : "false") + "\n" +
            "    smart_resizing = " + (theme.hyprSmartResizing ? "true" : "false") + "\n" +
            "    force_split = " + theme.hyprForceSplit + "\n" +
            "    pseudotile = " + (theme.hyprPseudotile ? "true" : "false") + "\n" +
            "    special_scale_pct = " + theme.hyprSpecialScalePct + "\n" +
            "    master_mfact_pct = " + theme.hyprMasterMfactPct + "\n" +
            "    master_orientation = " + theme.hyprMasterOrientation + "\n" +
            "    master_smart_resizing = " + (theme.hyprMasterSmartResizing ? "true" : "false") + "\n" +
            "    master_drop_at_cursor = " + (theme.hyprMasterDropAtCursor ? "true" : "false") + "\n" +
            "    scrolling_col_width_pct = " + theme.hyprScrollingColWidthPct + "\n" +
            "    scrolling_direction = " + theme.hyprScrollingDirection + "\n" +
            "    scrolling_fullscreen_one = " + (theme.hyprScrollingFullscreenOne ? "true" : "false") + "\n" +
            "    scrolling_follow_focus = " + (theme.hyprScrollingFollowFocus ? "true" : "false") + "\n" +
            "    rounding_power_10 = " + theme.hyprRoundingPower10 + "\n" +
            "    active_opacity_pct = " + theme.hyprActiveOpacityPct + "\n" +
            "    inactive_opacity_pct = " + theme.hyprInactiveOpacityPct + "\n" +
            "    dim_inactive = " + (theme.hyprDimInactive ? "true" : "false") + "\n" +
            "    dim_strength_pct = " + theme.hyprDimStrengthPct + "\n" +
            "    dim_special_pct = " + theme.hyprDimSpecialPct + "\n" +
            "    blur_enabled = " + (theme.hyprBlurEnabled ? "true" : "false") + "\n" +
            "    blur_size = " + theme.hyprBlurSize + "\n" +
            "    blur_passes = " + theme.hyprBlurPasses + "\n" +
            "    blur_xray = " + (theme.hyprBlurXray ? "true" : "false") + "\n" +
            "    blur_special = " + (theme.hyprBlurSpecial ? "true" : "false") + "\n" +
            "    blur_popups = " + (theme.hyprBlurPopups ? "true" : "false") + "\n" +
            "    blur_ignore_opacity = " + (theme.hyprBlurIgnoreOpacity ? "true" : "false") + "\n" +
            "    blur_new_optimizations = " + (theme.hyprBlurNewOptimizations ? "true" : "false") + "\n" +
            "    blur_noise_pct = " + theme.hyprBlurNoisePct + "\n" +
            "    blur_contrast_pct = " + theme.hyprBlurContrastPct + "\n" +
            "    blur_brightness_pct = " + theme.hyprBlurBrightnessPct + "\n" +
            "    blur_vibrancy_pct = " + theme.hyprBlurVibrancyPct + "\n" +
            "    shadow_enabled = " + (theme.hyprShadowEnabled ? "true" : "false") + "\n" +
            "    shadow_range = " + theme.hyprShadowRange + "\n" +
            "    shadow_render_power = " + theme.hyprShadowRenderPower + "\n" +
            "    shadow_scale_pct = " + theme.hyprShadowScalePct + "\n" +
            "    shadow_ignore_window = " + (theme.hyprShadowIgnoreWindow ? "true" : "false") + "\n" +
            "    animations_enabled = " + (theme.hyprAnimationsEnabled ? "true" : "false") + "\n" +
            "    anim_speed_preset = " + theme.hyprAnimSpeedPreset + "\n" +
            "    windows_anim_style = " + theme.hyprWindowsAnimStyle + "\n" +
            "    workspace_anim_style = " + theme.hyprWorkspaceAnimStyle + "\n" +
            "    special_anim_style = " + theme.hyprSpecialAnimStyle + "\n" +
            "    workspace_wraparound = " + (theme.hyprWorkspaceWraparound ? "true" : "false") + "\n" +
            "    follow_mouse = " + theme.hyprFollowMouse + "\n" +
            "    mouse_refocus = " + (theme.hyprMouseRefocus ? "true" : "false") + "\n" +
            "    float_switch_override = " + theme.hyprFloatSwitchOverride + "\n" +
            "    mouse_sensitivity_pct = " + theme.hyprMouseSensitivityPct + "\n" +
            "    mouse_accel_profile = " + theme.hyprMouseAccelProfile + "\n" +
            "    force_no_accel = " + (theme.hyprForceNoAccel ? "true" : "false") + "\n" +
            "    left_handed = " + (theme.hyprLeftHanded ? "true" : "false") + "\n" +
            "    mouse_natural_scroll = " + (theme.hyprMouseNaturalScroll ? "true" : "false") + "\n" +
            "    kb_repeat_rate = " + theme.hyprKbRepeatRate + "\n" +
            "    kb_repeat_delay = " + theme.hyprKbRepeatDelay + "\n" +
            "    numlock_by_default = " + (theme.hyprNumlockByDefault ? "true" : "false") + "\n" +
            "    touchpad_natural_scroll = " + (theme.hyprTouchpadNaturalScroll ? "true" : "false") + "\n" +
            "    touchpad_disable_while_typing = " + (theme.hyprTouchpadDisableWhileTyping ? "true" : "false") + "\n" +
            "    touchpad_tap_to_click = " + (theme.hyprTouchpadTapToClick ? "true" : "false") + "\n" +
            "    touchpad_tap_and_drag = " + (theme.hyprTouchpadTapAndDrag ? "true" : "false") + "\n" +
            "    touchpad_clickfinger = " + (theme.hyprTouchpadClickfinger ? "true" : "false") + "\n" +
            "    touchpad_scroll_factor_pct = " + theme.hyprTouchpadScrollFactorPct + "\n" +
            "    swipe_fingers = " + theme.hyprSwipeFingers + "\n" +
            "    swipe_distance = " + theme.hyprSwipeDistance + "\n" +
            "    swipe_invert = " + (theme.hyprSwipeInvert ? "true" : "false") + "\n" +
            "    swipe_forever = " + (theme.hyprSwipeForever ? "true" : "false") + "\n" +
            "    cursor_size = " + theme.hyprCursorSize + "\n" +
            "    cursor_timeout = " + theme.hyprCursorTimeout + "\n" +
            "    cursor_hide_on_key = " + (theme.hyprCursorHideOnKey ? "true" : "false") + "\n" +
            "    cursor_warp_on_ws = " + (theme.hyprCursorWarpOnWs ? "true" : "false") + "\n" +
            "    cursor_zoom_pct = " + theme.hyprCursorZoomPct + "\n" +
            "    groupbar_enabled = " + (theme.hyprGroupbarEnabled ? "true" : "false") + "\n" +
            "    groupbar_height = " + theme.hyprGroupbarHeight + "\n" +
            "    groupbar_font_size = " + theme.hyprGroupbarFontSize + "\n" +
            "    groupbar_gradients = " + (theme.hyprGroupbarGradients ? "true" : "false") + "\n" +
            "    group_auto = " + (theme.hyprGroupAuto ? "true" : "false") + "\n" +
            "    vrr = " + theme.hyprVrr + "\n" +
            "    vfr = " + (theme.hyprVfr ? "true" : "false") + "\n" +
            "    direct_scanout = " + theme.hyprDirectScanout + "\n" +
            "    xwayland_zero_scaling = " + (theme.hyprXwaylandZeroScaling ? "true" : "false") + "\n" +
            "    xwayland_nearest = " + (theme.hyprXwaylandNearest ? "true" : "false") + "\n" +
            "    animate_manual_resizes = " + (theme.hyprAnimateManualResizes ? "true" : "false") + "\n" +
            "    animate_mouse_dragging = " + (theme.hyprAnimateMouseDragging ? "true" : "false") + "\n" +
            "    focus_on_activate = " + (theme.hyprFocusOnActivate ? "true" : "false") + "\n" +
            "    middle_click_paste = " + (theme.hyprMiddleClickPaste ? "true" : "false") + "\n" +
            "    enable_swallow = " + (theme.hyprEnableSwallow ? "true" : "false") + "\n" +
            "    close_special_on_empty = " + (theme.hyprCloseSpecialOnEmpty ? "true" : "false") + "\n" +
            "    disable_hyprland_logo = " + (theme.hyprDisableHyprlandLogo ? "true" : "false") + "\n" +
            "    allow_workspace_cycles = " + (theme.hyprAllowWorkspaceCycles ? "true" : "false") + "\n" +
            "    back_and_forth = " + (theme.hyprBackAndForth ? "true" : "false") + "\n" +
            "    pass_mouse_when_bound = " + (theme.hyprPassMouseWhenBound ? "true" : "false") + "\n" +
            "    monitor_scale = " + theme.hyprMonitorScale + "\n" +
            "    monitor_mode = " + theme.hyprMonitorMode + "\n" +
            "    monitor_transform = " + theme.hyprMonitorTransform + "\n" +
            "    bezier_preset = " + theme.hyprBezierPreset + "\n" +
            "    bezier_p1x_pct = " + theme.hyprBezierP1XPct + "\n" +
            "    bezier_p1y_pct = " + theme.hyprBezierP1YPct + "\n" +
            "    bezier_p2x_pct = " + theme.hyprBezierP2XPct + "\n" +
            "    bezier_p2y_pct = " + theme.hyprBezierP2YPct + "\n" +
            "    cursor_theme = " + theme.hyprCursorTheme + "\n" +
            "    active_profile = " + theme.hyprActiveProfile + "\n" +
            "    custom_window_rules = " + (theme.hyprCustomWindowRulesStr || "") + "\n" +
            "    custom_env_vars = " + (theme.hyprCustomEnvVarsStr || "") + "\n" +
            "    custom_autostart = " + (theme.hyprCustomAutostartStr || "") + "\n" +
            "    custom_overrides = " + (theme.hyprCustomOverridesStr || "") + "\n" +
            "    custom_keybinds = " + (theme.hyprCustomKeybindsStr || "") + "\n" +
            "}\n\n" +
            "apps {\n" +
            "    files = " + theme.defaultFilesCmd + "\n" +
            "    terminal = " + theme.defaultTerminalCmd + "\n" +
            "    browser = " + theme.defaultBrowserCmd + "\n" +
            "    code = " + theme.defaultCodeCmd + "\n" +
            "    music = " + theme.defaultMusicCmd + "\n" +
            "    chat = " + theme.defaultChatCmd + "\n" +
            "}\n\n" +
            "network {\n" +
            "    smart_wifi = " + (theme.smartWifiAutoSwitch ? "true" : "false") + "\n" +
            "    dns_preset = " + theme.wifiDnsPreset + "\n" +
            "    gaming_ping_mode = " + (theme.gamingPingMode ? "true" : "false") + "\n" +
            "    gaming_wmm_qos = " + (theme.gamingWmmDscpQos ? "true" : "false") + "\n" +
            "    gaming_busy_poll = " + (theme.gamingTcpBusyPoll ? "true" : "false") + "\n" +
            "    gaming_lock_bssid = " + (theme.gamingLockBssid ? "true" : "false") + "\n" +
            "    gaming_no_powersave = " + (theme.gamingWifiNoPowerSave ? "true" : "false") + "\n" +
            "}\n\n" +
            "audio {\n" +
            "    overamp_150 = " + (theme.audioOverampEnabled ? "true" : "false") + "\n" +
            "    bt_profile = " + theme.btAudioProfile + "\n" +
            "    bt_latency_ms = " + theme.btLatencyOffsetMs + "\n" +
            "}\n\n" +
            "power {\n" +
            "    profile = " + theme.powerProfile + "\n" +
            "    idle_lock_timeout_sec = " + theme.idleLockTimeoutSec + "\n" +
            "    idle_lock_ac_timeout_sec = " + theme.idleLockAcTimeoutSec + "\n" +
            "    idle_dim_lead_sec = " + theme.idleDimLeadSec + "\n" +
            "    idle_smart_media = " + (theme.idleSmartMedia ? "true" : "false") + "\n" +
            "    biometric_fprint = " + (theme.biometricFprintEnabled ? "true" : "false") + "\n" +
            "    biometric_howdy = " + (theme.biometricHowdyEnabled ? "true" : "false") + "\n" +
            "}\n\n" +
            "keyboard {\n" +
            "    layouts = " + theme.kbLayoutString + "\n" +
            "    variants = " + theme.kbVariantString + "\n" +
            "}\n\n" +
            "weather {\n" +
            "    city = " + (theme.weatherConfiguredCity || "Auto") + "\n" +
            "    timezone = " + (theme.weatherConfiguredTimezone || "UTC") + "\n" +
            "}\n\n" +
            "notifications {\n" +
            "    dnd = " + (theme.dndActive ? "true" : "false") + "\n" +
            "    popups_enabled = " + (theme.notifPopupsEnabled ? "true" : "false") + "\n" +
            "    popup_position = " + (theme.notifPopupPosition || "auto") + "\n" +
            "    popup_timeout_ms = " + theme.notifPopupTimeoutMs + "\n" +
            "    popup_max_visible = " + theme.notifPopupMaxVisible + "\n" +
            "    sound_enabled = " + (theme.notifSoundEnabled ? "true" : "false") + "\n" +
            "    sound_preset = " + (theme.notifSoundPreset || "crystal") + "\n" +
            "    critical_sound_preset = " + (theme.notifCriticalSoundPreset || "urgent") + "\n" +
            "    sound_volume_pct = " + theme.notifSoundVolumePct + "\n" +
            "    sound_custom_path = " + (theme.notifSoundCustomPath || "") + "\n" +
            "}\n\n" +
            "clipboard {\n" +
            "    view_mode = " + (theme.clipboardViewMode || "cards") + "\n" +
            "    show_inspector = " + (theme.clipboardShowInspector ? "true" : "false") + "\n" +
            "    max_items = " + theme.clipboardMaxItems + "\n" +
            "}\n\n" +
            "widgets {\n" +
            "    clock = " + (theme.widgetClockEnabled ? "true" : "false") + "\n" +
            "    media = " + (theme.widgetMediaEnabled ? "true" : "false") + "\n" +
            "    calendar = " + (theme.widgetCalendarEnabled ? "true" : "false") + "\n" +
            "    system = " + (theme.widgetSystemEnabled ? "true" : "false") + "\n" +
            "    notes = " + (theme.widgetNotesEnabled ? "true" : "false") + "\n" +
            "    locked = " + (theme.widgetsLocked ? "true" : "false") + "\n" +
            "    scale_pct = " + theme.widgetsScalePct + "\n" +
            "    opacity_pct = " + theme.widgetsOpacityPct + "\n" +
            "    positions = " + (theme.widgetPositionsStr || "") + "\n" +
            "    enabled_plugins = " + (theme.enabledPluginsStr || "") + "\n" +
            "}\n";

        const hyprUserLua =
            "-- Generado automáticamente por Nimbo Shell · Persistente al recargar Hyprland\n" +
            buildHyprConfigLuaBody() + "\n";

        const postCmd = (typeof followupCmd === "string" && followupCmd.length > 0) ? followupCmd : "";
        Quickshell.execDetached([
            "sh", "-c",
            "NIMBO_DIR=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo\"; " +
            "mkdir -p \"$NIMBO_DIR\" && " +
            "CONF_LINK=\"$NIMBO_DIR/nimbo.conf\"; " +
            "if [ -e \"$CONF_LINK\" ] || [ -L \"$CONF_LINK\" ]; then " +
            "  REAL_CONF=$(realpath \"$CONF_LINK\" 2>/dev/null || readlink -f \"$CONF_LINK\" 2>/dev/null || printf '%s' \"$CONF_LINK\"); " +
            "  if [ -L \"$CONF_LINK\" ] && { [ ! -w \"$REAL_CONF\" ] || [ ! -w \"$(dirname \"$REAL_CONF\")\" ]; }; then " +
            "    rm -f \"$CONF_LINK\"; " +
            "    REAL_CONF=\"$CONF_LINK\"; " +
            "  fi; " +
            "else " +
            "  REAL_CONF=\"$CONF_LINK\"; " +
            "fi && " +
            "mkdir -p \"$(dirname \"$REAL_CONF\")\" && " +
            "CONF_TMP=\"${REAL_CONF}.tmp.$$\" && " +
            "printf '%s' \"$1\" > \"$CONF_TMP\" && " +
            "mv -f \"$CONF_TMP\" \"$REAL_CONF\" && " +
            "HYPR_USER=\"$NIMBO_DIR/hypr-user.lua\" && " +
            "HYPR_TMP=\"${HYPR_USER}.tmp.$$\" && " +
            "printf '%s' \"$2\" > \"$HYPR_TMP\" && " +
            _preserveNimboUserLuaCmd +
            "mv -f \"$HYPR_TMP\" \"$HYPR_USER\" && " +
            "if [ -n \"$3\" ]; then " +
            "  export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "  sh -c \"$3\"; " +
            "fi",
            "sh",
            confText,
            hyprUserLua,
            postCmd
        ]);
    }

    property var shellReadyTimer: Timer {
        interval: 90
        repeat: false
        onTriggered: {
            if (!svc.theme) return;
            svc.theme.shellReady = true;
        }
    }

    property var shellFallbackTimer: Timer {
        interval: 500
        repeat: false
        running: true
        onTriggered: {
            if (!svc.theme) return;
            if (!svc.theme.shellReady) svc.theme.shellReady = true;
        }
    }

    property var configLoadProc: Process {
        property string currentSection: ""
        onStarted: {
            currentSection = "";
            svc.configSaveTimer.stop();
            if (!svc.theme) return;
            svc.theme._loadingConfig = true;
            svc.theme._hasExplicitWallpaperConf = false;
            svc.theme.configLoaded = false;
            svc.theme.osdBootSettled = false;
            svc.theme.osdBootSettleTimer.stop();
        }
        command: [
            "sh", "-c",
            "CONF_DIR=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo\"; " +
            "if [ -f \"$CONF_DIR/defaults.conf\" ]; then " +
            "  cat \"$CONF_DIR/defaults.conf\"; printf '\\n'; " +
            "elif [ -L \"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/nimbo\" ]; then " +
            "  DEF_CONF=\"$(dirname \"$(readlink -f \"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/nimbo\")\")/nimbo/defaults.conf\"; " +
            "  [ -f \"$DEF_CONF\" ] && { cat \"$DEF_CONF\"; printf '\\n'; }; " +
            "fi; " +
            "if [ -f \"$CONF_DIR/nimbo.conf\" ]; then " +
            "  cat \"$CONF_DIR/nimbo.conf\"; " +
            "elif [ -L \"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/nimbo\" ]; then " +
            "  CONF=\"$(dirname \"$(readlink -f \"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/nimbo\")\")/nimbo/nimbo.conf\"; " +
            "  [ -f \"$CONF\" ] && cat \"$CONF\"; " +
            "fi"
        ]
        running: true
        onExited: {
            if (!svc.theme) return;
            svc.theme.withConfigGuard(() => {
                svc.theme.syncActiveWallpaperPalette(false);
                if (svc.theme.smartWifiAutoSwitch && svc.theme.ethernetConnected && svc.theme.wifiEnabled) {
                    svc.theme.wifiDisabledBySmartEth = true;
                    svc.theme.wifiEnabled = false;
                    Quickshell.execDetached(["nmcli", "radio", "wifi", "off"]);
                }
            });
            svc.theme.unsavedChangesCount = 0;
            svc.configSaveTimer.stop();
            svc.theme._loadingConfig = false;
            svc.theme.configLoaded = true;
            svc.shellReadyTimer.restart();
            if (svc.theme.shellReady) {
                svc.theme._syncOsdBaselines();
                svc.theme.osdBootSettleTimer.restart();
            }
            svc.syncHyprlandRuntimeNow();
            svc.refreshHyprMonitors();
            svc.theme.refreshFastfetchGallery();
            svc.theme.refreshPlugins();
            if (svc.theme.fastfetchLogoPath && svc.theme.fastfetchLogoPath !== svc.theme.defaultFetchLogoPath) {
                svc.theme.syncFastfetchConfigsNow();
            }
            if (svc.theme.widgetClockEnabled) {
                svc.theme.refreshWeather();
            }
            if (svc.theme.widgetCalendarEnabled) {
                svc.theme.calendarLoadProc.running = true;
            }
            if (svc.theme.widgetSystemEnabled && !svc.theme.telemetryProc.running) {
                svc.theme.telemetryProc.running = true;
            }
            if (svc.theme.widgetNotesEnabled) {
                svc.theme.loadDesktopNotes();
            }
        }
        stdout: SplitParser {
            onRead: line => {
                if (!svc.theme) return;
                const s = line.trim();
                if (!s || s.indexOf("#") === 0) return;
                if (s.endsWith("{")) {
                    svc.configLoadProc.currentSection = s.slice(0, -1).trim().toLowerCase();
                    return;
                }
                if (s === "}") {
                    svc.configLoadProc.currentSection = "";
                    return;
                }
                const eqIdx = s.indexOf("=");
                if (eqIdx === -1) return;
                const key = s.slice(0, eqIdx).trim().toLowerCase();
                const val = s.slice(eqIdx + 1).trim().replace(/^"|"$/g, "");
                const sec = svc.configLoadProc.currentSection;

                if (sec === "appearance" || !sec) {
                    if (key === "theme") svc.theme.isDark = (val === "dark" || val === "oscuro");
                    else if (key === "dynamic_colors") svc.theme.dynamicColors = (val === "true" || val === "1");
                    else if (key === "color_scheme" && val) {
                        const cs = val.trim().toLowerCase();
                        if (cs === "custom" || svc.theme.findCuratedScheme(cs) !== null) {
                            svc.theme.colorScheme = cs;
                        }
                    }
                    else if (key === "accent" && val) {
                        const cleanAcc = val.replace(/^#/, "").trim();
                        if (/^[0-9a-fA-F]{6}$/.test(cleanAcc)) {
                            svc.theme.configuredAccentHex = "#" + cleanAcc.toUpperCase();
                        }
                    }
                    else if (key === "hide_explicit") svc.theme.hideExplicitWallpapers = (val === "true" || val === "1");
                    else if (key === "classic_wallpapers") svc.theme.classicWallpapersStr = val;
                    else if (key === "explicit_wallpapers") svc.theme.explicitWallpapersStr = val;
                    else if (key === "fetch_logo" && val) svc.theme.fetchLogoPath = svc.theme.normalizeLogoSpec(val);
                    else if (key === "fastfetch_logo" && val) svc.theme.fastfetchLogoPath = svc.theme.normalizeLogoSpec(val);
                    else if (key === "window_radius") {
                        const r = parseInt(val, 10);
                        if (!isNaN(r) && r >= 0) svc.theme.windowRadius = r;
                    } else if (key === "wallpaper" && val) {
                        svc.theme._hasExplicitWallpaperConf = true;
                        svc.theme.activeWallpaperId = val;
                    }
                }
                if (sec === "bar" || !sec) {
                    if (key === "position" && (val === "bottom" || val === "top" || val === "left" || val === "right")) svc.theme.barPosition = val;
                    else if (key === "behavior" && (val === "always" || val === "autohide")) svc.theme.barBehavior = val;
                    else if (key === "preset") {
                        const bp = val.trim().toLowerCase();
                        if (bp === "island" || bp === "sumi" || bp === "frame") svc.theme.barPreset = bp;
                    }
                    else if (key === "screen_frame") svc.theme.screenFrameEnabled = (val === "true" || val === "1");
                    else if (key === "screen_frame_thickness") {
                        const sft = parseInt(val, 10);
                        if (!isNaN(sft) && sft >= 1 && sft <= 24) svc.theme.screenFrameThickness = sft;
                    }
                    else if (key === "island_selector") svc.theme.islandSelector = val;
                    else if (key === "window_dots") {
                        const wd = parseInt(val, 10);
                        if (!isNaN(wd) && wd >= 1 && wd <= 5) svc.theme.windowDotsCount = wd;
                    }
                    else if (key === "desktop_count") {
                        const dc = parseInt(val, 10);
                        if (!isNaN(dc) && dc >= 1 && dc <= 9) svc.theme.desktopCount = dc;
                    }
                    else if (key === "auto_create_desktop") svc.theme.autoCreateDesktop = (val === "true" || val === "1");
                    else if (key === "open_app_dots") svc.theme.openAppDots = (val === "true");
                    else if (key === "elevated_bubble") svc.theme.elevatedBubble = (val === "true");
                    else if (key === "clock_24h") svc.theme.clock24h = (val === "true");
                    else if (key === "clock_seconds") svc.theme.clockShowSeconds = (val === "true" || val === "1");
                }
                if (sec === "hyprland") {
                    const nVal = parseInt(val, 10);
                    const bVal = (val === "true" || val === "1");
                    if (key === "layout" && (val === "dwindle" || val === "master" || val === "scrolling")) svc.theme.hyprLayout = val;
                    else if (key === "gaps_in" && !isNaN(nVal)) svc.theme.hyprGapsIn = nVal;
                    else if (key === "gaps_out" && !isNaN(nVal)) svc.theme.hyprGapsOut = nVal;
                    else if (key === "gaps_workspaces" && !isNaN(nVal)) svc.theme.hyprGapsWorkspaces = nVal;
                    else if (key === "border_size" && !isNaN(nVal)) svc.theme.hyprBorderSize = nVal;
                    else if (key === "resize_on_border") svc.theme.hyprResizeOnBorder = bVal;
                    else if (key === "extend_border_grab_area" && !isNaN(nVal)) svc.theme.hyprExtendBorderGrabArea = nVal;
                    else if (key === "hover_icon_on_border") svc.theme.hyprHoverIconOnBorder = bVal;
                    else if (key === "allow_tearing") svc.theme.hyprAllowTearing = bVal;
                    else if (key === "no_focus_fallback") svc.theme.hyprNoFocusFallback = bVal;
                    else if (key === "snap_enabled") svc.theme.hyprSnapEnabled = bVal;
                    else if (key === "snap_window_gap" && !isNaN(nVal)) svc.theme.hyprSnapWindowGap = nVal;
                    else if (key === "snap_monitor_gap" && !isNaN(nVal)) svc.theme.hyprSnapMonitorGap = nVal;
                    else if (key === "snap_border_overlap") svc.theme.hyprSnapBorderOverlap = bVal;
                    else if (key === "preserve_split") svc.theme.hyprPreserveSplit = bVal;
                    else if (key === "smart_split") svc.theme.hyprSmartSplit = bVal;
                    else if (key === "smart_resizing") svc.theme.hyprSmartResizing = bVal;
                    else if (key === "force_split" && !isNaN(nVal)) svc.theme.hyprForceSplit = nVal;
                    else if (key === "pseudotile") svc.theme.hyprPseudotile = bVal;
                    else if (key === "special_scale_pct" && !isNaN(nVal)) svc.theme.hyprSpecialScalePct = nVal;
                    else if (key === "master_mfact_pct" && !isNaN(nVal)) svc.theme.hyprMasterMfactPct = nVal;
                    else if (key === "master_orientation" && val) svc.theme.hyprMasterOrientation = val;
                    else if (key === "master_smart_resizing") svc.theme.hyprMasterSmartResizing = bVal;
                    else if (key === "master_drop_at_cursor") svc.theme.hyprMasterDropAtCursor = bVal;
                    else if (key === "scrolling_col_width_pct" && !isNaN(nVal)) svc.theme.hyprScrollingColWidthPct = nVal;
                    else if (key === "scrolling_direction" && val) svc.theme.hyprScrollingDirection = val;
                    else if (key === "scrolling_fullscreen_one") svc.theme.hyprScrollingFullscreenOne = bVal;
                    else if (key === "scrolling_follow_focus") svc.theme.hyprScrollingFollowFocus = bVal;
                    else if (key === "rounding_power_10" && !isNaN(nVal)) svc.theme.hyprRoundingPower10 = nVal;
                    else if (key === "active_opacity_pct" && !isNaN(nVal)) svc.theme.hyprActiveOpacityPct = nVal;
                    else if (key === "inactive_opacity_pct" && !isNaN(nVal)) svc.theme.hyprInactiveOpacityPct = nVal;
                    else if (key === "dim_inactive") svc.theme.hyprDimInactive = bVal;
                    else if (key === "dim_strength_pct" && !isNaN(nVal)) svc.theme.hyprDimStrengthPct = nVal;
                    else if (key === "dim_special_pct" && !isNaN(nVal)) svc.theme.hyprDimSpecialPct = nVal;
                    else if (key === "blur_enabled") svc.theme.hyprBlurEnabled = bVal;
                    else if (key === "blur_size" && !isNaN(nVal)) svc.theme.hyprBlurSize = nVal;
                    else if (key === "blur_passes" && !isNaN(nVal)) svc.theme.hyprBlurPasses = nVal;
                    else if (key === "blur_xray") svc.theme.hyprBlurXray = bVal;
                    else if (key === "blur_special") svc.theme.hyprBlurSpecial = bVal;
                    else if (key === "blur_popups") svc.theme.hyprBlurPopups = bVal;
                    else if (key === "blur_ignore_opacity") svc.theme.hyprBlurIgnoreOpacity = bVal;
                    else if (key === "blur_new_optimizations") svc.theme.hyprBlurNewOptimizations = bVal;
                    else if (key === "blur_noise_pct" && !isNaN(nVal)) svc.theme.hyprBlurNoisePct = nVal;
                    else if (key === "blur_contrast_pct" && !isNaN(nVal)) svc.theme.hyprBlurContrastPct = nVal;
                    else if (key === "blur_brightness_pct" && !isNaN(nVal)) svc.theme.hyprBlurBrightnessPct = nVal;
                    else if (key === "blur_vibrancy_pct" && !isNaN(nVal)) svc.theme.hyprBlurVibrancyPct = nVal;
                    else if (key === "shadow_enabled") svc.theme.hyprShadowEnabled = bVal;
                    else if (key === "shadow_range" && !isNaN(nVal)) svc.theme.hyprShadowRange = nVal;
                    else if (key === "shadow_render_power" && !isNaN(nVal)) svc.theme.hyprShadowRenderPower = nVal;
                    else if (key === "shadow_scale_pct" && !isNaN(nVal)) svc.theme.hyprShadowScalePct = nVal;
                    else if (key === "shadow_ignore_window") svc.theme.hyprShadowIgnoreWindow = bVal;
                    else if (key === "animations_enabled") svc.theme.hyprAnimationsEnabled = bVal;
                    else if (key === "anim_speed_preset" && val) svc.theme.hyprAnimSpeedPreset = val;
                    else if (key === "windows_anim_style" && val) svc.theme.hyprWindowsAnimStyle = val;
                    else if (key === "workspace_anim_style" && val) svc.theme.hyprWorkspaceAnimStyle = val;
                    else if (key === "special_anim_style" && val) svc.theme.hyprSpecialAnimStyle = val;
                    else if (key === "workspace_wraparound") svc.theme.hyprWorkspaceWraparound = bVal;
                    else if (key === "follow_mouse" && !isNaN(nVal)) svc.theme.hyprFollowMouse = nVal;
                    else if (key === "mouse_refocus") svc.theme.hyprMouseRefocus = bVal;
                    else if (key === "float_switch_override" && !isNaN(nVal)) svc.theme.hyprFloatSwitchOverride = nVal;
                    else if (key === "mouse_sensitivity_pct" && !isNaN(nVal)) svc.theme.hyprMouseSensitivityPct = nVal;
                    else if (key === "mouse_accel_profile" && val) svc.theme.hyprMouseAccelProfile = val;
                    else if (key === "force_no_accel") svc.theme.hyprForceNoAccel = bVal;
                    else if (key === "left_handed") svc.theme.hyprLeftHanded = bVal;
                    else if (key === "mouse_natural_scroll") svc.theme.hyprMouseNaturalScroll = bVal;
                    else if (key === "kb_repeat_rate" && !isNaN(nVal)) svc.theme.hyprKbRepeatRate = nVal;
                    else if (key === "kb_repeat_delay" && !isNaN(nVal)) svc.theme.hyprKbRepeatDelay = nVal;
                    else if (key === "numlock_by_default") svc.theme.hyprNumlockByDefault = bVal;
                    else if (key === "touchpad_natural_scroll") svc.theme.hyprTouchpadNaturalScroll = bVal;
                    else if (key === "touchpad_disable_while_typing") svc.theme.hyprTouchpadDisableWhileTyping = bVal;
                    else if (key === "touchpad_tap_to_click") svc.theme.hyprTouchpadTapToClick = bVal;
                    else if (key === "touchpad_tap_and_drag") svc.theme.hyprTouchpadTapAndDrag = bVal;
                    else if (key === "touchpad_clickfinger") svc.theme.hyprTouchpadClickfinger = bVal;
                    else if (key === "touchpad_scroll_factor_pct" && !isNaN(nVal)) svc.theme.hyprTouchpadScrollFactorPct = nVal;
                    else if (key === "swipe_fingers" && !isNaN(nVal)) svc.theme.hyprSwipeFingers = nVal;
                    else if (key === "swipe_distance" && !isNaN(nVal)) svc.theme.hyprSwipeDistance = nVal;
                    else if (key === "swipe_invert") svc.theme.hyprSwipeInvert = bVal;
                    else if (key === "swipe_forever") svc.theme.hyprSwipeForever = bVal;
                    else if (key === "cursor_size" && !isNaN(nVal)) svc.theme.hyprCursorSize = nVal;
                    else if (key === "cursor_timeout" && !isNaN(nVal)) svc.theme.hyprCursorTimeout = nVal;
                    else if (key === "cursor_hide_on_key") svc.theme.hyprCursorHideOnKey = bVal;
                    else if (key === "cursor_warp_on_ws") svc.theme.hyprCursorWarpOnWs = bVal;
                    else if (key === "cursor_zoom_pct" && !isNaN(nVal)) svc.theme.hyprCursorZoomPct = nVal;
                    else if (key === "groupbar_enabled") svc.theme.hyprGroupbarEnabled = bVal;
                    else if (key === "groupbar_height" && !isNaN(nVal)) svc.theme.hyprGroupbarHeight = nVal;
                    else if (key === "groupbar_font_size" && !isNaN(nVal)) svc.theme.hyprGroupbarFontSize = nVal;
                    else if (key === "groupbar_gradients") svc.theme.hyprGroupbarGradients = bVal;
                    else if (key === "group_auto") svc.theme.hyprGroupAuto = bVal;
                    else if (key === "vrr" && !isNaN(nVal)) svc.theme.hyprVrr = nVal;
                    else if (key === "vfr") svc.theme.hyprVfr = bVal;
                    else if (key === "direct_scanout" && !isNaN(nVal)) svc.theme.hyprDirectScanout = nVal;
                    else if (key === "xwayland_zero_scaling") svc.theme.hyprXwaylandZeroScaling = bVal;
                    else if (key === "xwayland_nearest") svc.theme.hyprXwaylandNearest = bVal;
                    else if (key === "animate_manual_resizes") svc.theme.hyprAnimateManualResizes = bVal;
                    else if (key === "animate_mouse_dragging") svc.theme.hyprAnimateMouseDragging = bVal;
                    else if (key === "focus_on_activate") svc.theme.hyprFocusOnActivate = bVal;
                    else if (key === "middle_click_paste") svc.theme.hyprMiddleClickPaste = bVal;
                    else if (key === "enable_swallow") svc.theme.hyprEnableSwallow = bVal;
                    else if (key === "close_special_on_empty") svc.theme.hyprCloseSpecialOnEmpty = bVal;
                    else if (key === "disable_hyprland_logo") svc.theme.hyprDisableHyprlandLogo = bVal;
                    else if (key === "allow_workspace_cycles") svc.theme.hyprAllowWorkspaceCycles = bVal;
                    else if (key === "back_and_forth") svc.theme.hyprBackAndForth = bVal;
                    else if (key === "pass_mouse_when_bound") svc.theme.hyprPassMouseWhenBound = bVal;
                    else if (key === "monitor_scale" && val) svc.theme.hyprMonitorScale = val;
                    else if (key === "monitor_mode" && val) svc.theme.hyprMonitorMode = val;
                    else if (key === "monitor_transform" && !isNaN(nVal)) svc.theme.hyprMonitorTransform = nVal;
                    else if (key === "bezier_preset" && val) svc.theme.hyprBezierPreset = val;
                    else if (key === "bezier_p1x_pct" && !isNaN(nVal)) svc.theme.hyprBezierP1XPct = nVal;
                    else if (key === "bezier_p1y_pct" && !isNaN(nVal)) svc.theme.hyprBezierP1YPct = nVal;
                    else if (key === "bezier_p2x_pct" && !isNaN(nVal)) svc.theme.hyprBezierP2XPct = nVal;
                    else if (key === "bezier_p2y_pct" && !isNaN(nVal)) svc.theme.hyprBezierP2YPct = nVal;
                    else if (key === "cursor_theme" && val) svc.theme.hyprCursorTheme = val;
                    else if (key === "active_profile" && val) svc.theme.hyprActiveProfile = val;
                    else if (key === "custom_window_rules") svc.theme.hyprCustomWindowRulesStr = val;
                    else if (key === "custom_env_vars") svc.theme.hyprCustomEnvVarsStr = val;
                    else if (key === "custom_autostart") svc.theme.hyprCustomAutostartStr = val;
                    else if (key === "custom_overrides") svc.theme.hyprCustomOverridesStr = val;
                    else if (key === "custom_keybinds") svc.theme.hyprCustomKeybindsStr = val;
                }
                if (sec === "apps") {
                    const normAppVal = svc.theme.normalizeAppCommand(val);
                    if (key === "files" && normAppVal) svc.theme.defaultFilesCmd = normAppVal;
                    else if (key === "terminal" && normAppVal) svc.theme.defaultTerminalCmd = normAppVal;
                    else if (key === "browser" && normAppVal) svc.theme.defaultBrowserCmd = normAppVal;
                    else if (key === "code" && normAppVal) svc.theme.defaultCodeCmd = normAppVal;
                    else if (key === "music" && normAppVal) svc.theme.defaultMusicCmd = normAppVal;
                    else if (key === "chat" && normAppVal) svc.theme.defaultChatCmd = normAppVal;
                }
                if (sec === "network") {
                    if (key === "smart_wifi") svc.theme.smartWifiAutoSwitch = (val === "true" || val === "1");
                    else if (key === "dns_preset" && val) svc.theme.wifiDnsPreset = val;
                    else if (key === "gaming_ping_mode") svc.theme.gamingPingMode = (val === "true" || val === "1");
                    else if (key === "gaming_wmm_qos") svc.theme.gamingWmmDscpQos = (val === "true" || val === "1");
                    else if (key === "gaming_busy_poll") svc.theme.gamingTcpBusyPoll = (val === "true" || val === "1");
                    else if (key === "gaming_lock_bssid") svc.theme.gamingLockBssid = (val === "true" || val === "1");
                    else if (key === "gaming_no_powersave") svc.theme.gamingWifiNoPowerSave = (val === "true" || val === "1");
                }
                if (sec === "audio") {
                    if (key === "overamp_150") svc.theme.audioOverampEnabled = (val === "true");
                    else if (key === "bt_profile" && val) svc.theme.btAudioProfile = val;
                    else if (key === "bt_latency_ms") {
                        const ms = parseInt(val, 10);
                        if (!isNaN(ms)) svc.theme.btLatencyOffsetMs = ms;
                    }
                }
                if (sec === "power") {
                    if (key === "profile" && (val === "power-saver" || val === "balanced" || val === "performance")) {
                        svc.theme.powerProfile = val;
                    } else if (key === "idle_lock_timeout_sec") {
                        const secVal = parseInt(val, 10);
                        if (!isNaN(secVal) && secVal >= 0 && secVal <= 7200) {
                            svc.theme.idleLockTimeoutSec = secVal;
                        }
                    } else if (key === "idle_lock_ac_timeout_sec") {
                        const acSecVal = parseInt(val, 10);
                        if (!isNaN(acSecVal) && acSecVal >= 0 && acSecVal <= 7200) {
                            svc.theme.idleLockAcTimeoutSec = acSecVal;
                        }
                    } else if (key === "idle_dim_lead_sec") {
                        const dimSec = parseInt(val, 10);
                        if (!isNaN(dimSec) && dimSec >= 0 && dimSec <= 60) {
                            svc.theme.idleDimLeadSec = dimSec;
                            if (dimSec > 0) svc.theme._lastIdleDimLeadSec = dimSec;
                        }
                    } else if (key === "idle_smart_media") {
                        svc.theme.idleSmartMedia = (val === "true" || val === "1" || val === "on" || val === "yes");
                    } else if (key === "biometric_fprint") {
                        svc.theme.biometricFprintEnabled = (val === "true" || val === "1");
                    } else if (key === "biometric_howdy") {
                        svc.theme.biometricHowdyEnabled = (val === "true" || val === "1");
                    }
                }
                if (sec === "keyboard") {
                    if (key === "layouts" && val) svc.theme.kbLayoutString = val;
                    else if (key === "variants") svc.theme.kbVariantString = val;
                }
                if (sec === "weather") {
                    if (key === "city" && val) {
                        svc.theme.weatherConfiguredCity = val;
                        svc.theme.weatherCity = val;
                    } else if (key === "timezone" && val) {
                        svc.theme.weatherConfiguredTimezone = val;
                        svc.theme.weatherTimezone = val;
                    }
                }
                if (sec === "notifications") {
                    const bVal = (val === "true" || val === "1");
                    const nVal = parseInt(val, 10);
                    if (key === "dnd") svc.theme.dndActive = bVal;
                    else if (key === "popups_enabled") svc.theme.notifPopupsEnabled = bVal;
                    else if (key === "popup_position" && (
                        val === "auto" || val === "top-right" || val === "top-left" ||
                        val === "bottom-right" || val === "bottom-left" || val === "top-center"
                    )) {
                        svc.theme.notifPopupPosition = val;
                    } else if (key === "popup_timeout_ms" && !isNaN(nVal)) {
                        svc.theme.notifPopupTimeoutMs = Math.max(1500, Math.min(30000, nVal));
                    } else if (key === "popup_max_visible" && !isNaN(nVal)) {
                        svc.theme.notifPopupMaxVisible = Math.max(1, Math.min(6, nVal));
                    } else if (key === "sound_enabled") {
                        svc.theme.notifSoundEnabled = bVal;
                    } else if (key === "sound_preset" && (
                        val === "crystal" || val === "chime" || val === "droplet" ||
                        val === "pulse" || val === "system" || val === "custom"
                    )) {
                        svc.theme.notifSoundPreset = val;
                    } else if (key === "critical_sound_preset" && (
                        val === "urgent" || val === "radar" || val === "crystal" ||
                        val === "chime" || val === "system" || val === "custom"
                    )) {
                        svc.theme.notifCriticalSoundPreset = val;
                    } else if (key === "sound_volume_pct" && !isNaN(nVal)) {
                        svc.theme.notifSoundVolumePct = Math.max(0, Math.min(100, nVal));
                    } else if (key === "sound_custom_path") {
                        svc.theme.notifSoundCustomPath = val;
                    }
                }
                if (sec === "clipboard") {
                    if (key === "view_mode" && (val === "cards" || val === "grid")) svc.theme.clipboardViewMode = val;
                    else if (key === "show_inspector") svc.theme.clipboardShowInspector = (val === "true" || val === "1");
                    else if (key === "max_items") {
                        const mx = parseInt(val, 10);
                        if (!isNaN(mx) && mx >= 10 && mx <= 250) svc.theme.clipboardMaxItems = mx;
                    }
                }
                if (sec === "widgets") {
                    const bVal = (val === "true" || val === "1");
                    const nVal = parseInt(val, 10);
                    if (key === "clock") svc.theme.widgetClockEnabled = bVal;
                    else if (key === "media") svc.theme.widgetMediaEnabled = bVal;
                    else if (key === "calendar") svc.theme.widgetCalendarEnabled = bVal;
                    else if (key === "system") svc.theme.widgetSystemEnabled = bVal;
                    else if (key === "notes") svc.theme.widgetNotesEnabled = bVal;
                    else if (key === "locked") svc.theme.widgetsLocked = bVal;
                    else if (key === "scale_pct" && !isNaN(nVal)) {
                        svc.theme.widgetsScalePct = Math.max(75, Math.min(135, nVal));
                    } else if (key === "opacity_pct" && !isNaN(nVal)) {
                        svc.theme.widgetsOpacityPct = Math.max(35, Math.min(100, nVal));
                    } else if (key === "positions") {
                        svc.theme.widgetPositionsStr = val;
                    } else if (key === "enabled_plugins") {
                        svc.theme.enabledPluginsStr = val;
                    }
                }
            }
        }
    }

}
