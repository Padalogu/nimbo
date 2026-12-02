import QtQuick
import Quickshell
import Quickshell.Services.Notifications

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 8B. SERVIDOR NATIVO DE NOTIFICACIONES (D-Bus `org.freedesktop.Notifications`)
    // =========================================================================
    property bool dndActive: false
    onDndActiveChanged: {
        if (dndActive && (popupNotifications || []).length > 0) {
            popupNotifications = [];
            popupHovered = false;
        }
        if (!theme) return;
        theme.scheduleSaveConfig();
        if (theme.osdBootSettled && !theme._loadingConfig) {
            theme.triggerOsd(
                "dnd",
                dndActive ? "bell-off" : "bell",
                dndActive ? "No molestar activo" : "Notificaciones activas",
                dndActive ? "Popups y alertas silenciados" : "Alertas en tiempo real habilitadas",
                0,
                100,
                false,
                !dndActive,
                ""
            );
        }
    }

    property bool notifPopupsEnabled: true
    onNotifPopupsEnabledChanged: {
        if (!notifPopupsEnabled && (popupNotifications || []).length > 0) {
            popupNotifications = [];
            popupHovered = false;
        }
        if (theme) theme.scheduleSaveConfig();
    }

    property string notifPopupPosition: "auto"
    onNotifPopupPositionChanged: { if (theme) theme.scheduleSaveConfig(); }

    property int notifPopupTimeoutMs: 5000
    onNotifPopupTimeoutMsChanged: { if (theme) theme.scheduleSaveConfig(); }

    property int notifPopupMaxVisible: 3
    onNotifPopupMaxVisibleChanged: {
        const cap = Math.max(1, Math.min(6, notifPopupMaxVisible));
        if ((popupNotifications || []).length > cap) {
            popupNotifications = popupNotifications.slice(0, cap);
        }
        if (theme) theme.scheduleSaveConfig();
    }

    property bool notifSoundEnabled: true
    onNotifSoundEnabledChanged: { if (theme) theme.scheduleSaveConfig(); }

    property string notifSoundPreset: "crystal"
    onNotifSoundPresetChanged: { if (theme) theme.scheduleSaveConfig(); }

    property string notifCriticalSoundPreset: "urgent"
    onNotifCriticalSoundPresetChanged: { if (theme) theme.scheduleSaveConfig(); }

    property int notifSoundVolumePct: 75
    onNotifSoundVolumePctChanged: { if (theme) theme.scheduleSaveConfig(); }

    property string notifSoundCustomPath: ""
    onNotifSoundCustomPathChanged: { if (theme) theme.scheduleSaveConfig(); }

    property string notifRequestedSubTab: ""

    property var notificationsList: []
    property int unreadNotificationCount: 0
    readonly property int notificationCount: (notificationsList || []).length
    property int _notifSeq: 1

    // Cola efímera de popups flotantes (SOLO objetos JS planos — 0 punteros QObject C++)
    property var popupNotifications: []
    property bool popupHovered: false
    property double _popupHoverStartedMs: 0
    property int _popupKeySeq: 1
    property double _lastNotifSfxMs: 0
    property string _lastNotifSfxUrgency: "normal"

    onPopupHoveredChanged: {
        if (popupHovered) {
            _popupHoverStartedMs = Date.now();
        } else if (_popupHoverStartedMs > 0) {
            const exitMs = Date.now();
            const startHover = _popupHoverStartedMs;
            _popupHoverStartedMs = 0;
            const list = popupNotifications || [];
            if (list.length > 0) {
                const shifted = [];
                for (let i = 0; i < list.length; i++) {
                    const it = list[i];
                    if (!it) continue;
                    const effStart = Math.max(startHover, Number(it.createdAtMs || startHover));
                    const pausedDelta = Math.max(0, exitMs - effStart);
                    const nextExp = Number(it.expiresAtMs || exitMs) + pausedDelta;
                    shifted.push({
                        popupKey: it.popupKey,
                        id: it.id,
                        appName: it.appName,
                        desktopEntry: it.desktopEntry,
                        appIconSource: it.appIconSource,
                        summary: it.summary,
                        body: it.body,
                        urgency: it.urgency,
                        timeText: it.timeText,
                        actions: it.actions,
                        remainingMs: Math.max(120, nextExp - exitMs),
                        totalMs: it.totalMs,
                        createdAtMs: it.createdAtMs,
                        expiresAtMs: nextExp
                    });
                }
                popupNotifications = shifted;
            }
        }
    }

    property var popupExpiryTimer: Timer {
        interval: 200
        repeat: true
        running: (svc.popupNotifications || []).length > 0 && !svc.popupHovered
        onTriggered: svc.pruneExpiredPopups()
    }

    function pruneExpiredPopups() {
        if (popupHovered) return;
        const list = popupNotifications || [];
        if (list.length === 0) return;
        const nowMs = Date.now();
        let expiredAny = false;
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (!p || nowMs >= Number(p.expiresAtMs || 0)) {
                expiredAny = true;
                break;
            }
        }
        if (!expiredAny) return;
        const kept = [];
        for (let j = 0; j < list.length; j++) {
            const p = list[j];
            if (p && nowMs < Number(p.expiresAtMs || 0)) {
                kept.push(p);
            }
        }
        popupNotifications = kept;
    }

    function playNotificationSound(urgency, forcePreviewPreset) {
        const preview = String(forcePreviewPreset || "").trim();
        const isPreview = preview.length > 0;
        const isCrit = (urgency === "critical");

        if (!isPreview) {
            if (dndActive || !notifSoundEnabled || notifSoundVolumePct <= 0 || theme.audioMuted) {
                return;
            }
            const nowMs = Date.now();
            const isCritEscalation = isCrit && _lastNotifSfxUrgency !== "critical";
            if (!isCritEscalation && (nowMs - _lastNotifSfxMs) < 260) {
                return;
            }
            _lastNotifSfxMs = nowMs;
            _lastNotifSfxUrgency = urgency || "normal";
        }

        const preset = preview || (isCrit ? notifCriticalSoundPreset : notifSoundPreset) || "crystal";
        const vol = isPreview
            ? (notifSoundVolumePct > 0 ? Math.min(100, notifSoundVolumePct) : 50)
            : Math.max(0, Math.min(100, notifSoundVolumePct));

        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "if command -v nimbo >/dev/null 2>&1; then " +
            "  if [ \"$4\" = \"1\" ]; then nimbo sound-fx play \"$1\" --volume \"$2\" --custom \"$3\" --critical >/dev/null 2>&1; " +
            "  else nimbo sound-fx play \"$1\" --volume \"$2\" --custom \"$3\" >/dev/null 2>&1; fi; " +
            "elif [ -f /usr/share/sounds/freedesktop/stereo/message-new-instant.oga ]; then " +
            "  if command -v pw-play >/dev/null 2>&1; then pw-play /usr/share/sounds/freedesktop/stereo/message-new-instant.oga >/dev/null 2>&1; " +
            "  elif command -v paplay >/dev/null 2>&1; then paplay /usr/share/sounds/freedesktop/stereo/message-new-instant.oga >/dev/null 2>&1; fi; " +
            "fi",
            "sh",
            String(preset),
            String(vol),
            String(notifSoundCustomPath || ""),
            isCrit ? "1" : "0"
        ]);
    }

    property var notifServer: NotificationServer {
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notif => {
            svc.registerIncomingNotification(notif);
        }
    }

    function registerIncomingNotification(notif) {
        if (!notif) return;
        try {
            notif.tracked = true;
        } catch (e) {}

        const rawApp = (notif.appName || notif.desktopEntry || "Sistema").trim();
        const rawEntry = (notif.desktopEntry || notif.appName || "").trim();
        const rawIcon = (notif.appIcon || "").trim();
        const iconSrc = theme.resolveAppIdToIcon(rawEntry) || theme.resolveAppIdToIcon(rawApp) || theme.resolveAppIdToIcon(rawIcon);
        const cleanBody = String(notif.body || "").replace(/<[^>]*>/g, "").trim();
        const cleanSummary = String(notif.summary || rawApp || "Notificación").trim();
        const urg = notif.urgency === NotificationUrgency.Critical
            ? "critical"
            : (notif.urgency === NotificationUrgency.Low ? "low" : "normal");

        let hasDefaultAct = false;
        const actList = [];
        const popupActList = [];
        const rawActs = notif.actions || [];
        for (let i = 0; i < rawActs.length; i++) {
            const a = rawActs[i];
            if (!a) continue;
            const actId = String(a.identifier !== undefined ? a.identifier : i);
            const actText = String(a.text || "").trim();
            if (actId === "default") {
                hasDefaultAct = true;
            }
            const lowerTxt = actText.toLowerCase();
            const isImplicitDefault = (actId === "default") && (
                actText.length === 0 ||
                lowerTxt === "default" ||
                lowerTxt === "activate" ||
                lowerTxt === "activar" ||
                lowerTxt === "open" ||
                lowerTxt === "abrir" ||
                lowerTxt === "view" ||
                lowerTxt === "ver"
            );
            if (actText.length > 0 && !isImplicitDefault) {
                const actIdx = actList.length;
                actList.push({
                    id: actId,
                    text: actText,
                    rawAction: a
                });
                popupActList.push({
                    idx: actIdx,
                    id: actId,
                    text: actText
                });
            }
        }

        const now = new Date();
        const timeStr = Qt.formatTime(now, theme.clock24h ? "HH:mm" : "hh:mm AP");
        const isOpenPanel = theme.activeOverlay === "sub_notifications";

        const item = {
            id: _notifSeq++,
            appName: rawApp.length > 0 ? rawApp : "Sistema",
            desktopEntry: rawEntry,
            appIconSource: iconSrc,
            summary: cleanSummary,
            body: cleanBody,
            urgency: urg,
            timeText: timeStr,
            unread: !isOpenPanel,
            hasDefaultAction: hasDefaultAct,
            actions: actList,
            rawNotif: notif
        };

        const next = [item].concat(notificationsList || []).slice(0, 50);
        notificationsList = next;
        recomputeUnreadNotifications();

        playNotificationSound(urg, "");

        if (notifPopupsEnabled && !dndActive) {
            const baseTimeout = Math.max(1500, Math.min(30000, notifPopupTimeoutMs || 5000));
            const totalMs = (urg === "critical") ? Math.max(baseTimeout, 8500) : baseTimeout;
            const nowMs = Date.now();
            const popupItem = {
                popupKey: _popupKeySeq++,
                id: item.id,
                appName: item.appName,
                desktopEntry: item.desktopEntry,
                appIconSource: item.appIconSource,
                summary: item.summary,
                body: item.body,
                urgency: urg,
                timeText: timeStr,
                actions: popupActList,
                remainingMs: totalMs,
                totalMs: totalMs,
                createdAtMs: nowMs,
                expiresAtMs: nowMs + totalMs
            };
            const curPopups = popupNotifications || [];
            const filteredPopups = [];
            for (let k = 0; k < curPopups.length; k++) {
                if (curPopups[k] && curPopups[k].id !== item.id) {
                    filteredPopups.push(curPopups[k]);
                }
            }
            const maxVis = Math.max(1, Math.min(6, notifPopupMaxVisible || 3));
            popupNotifications = [popupItem].concat(filteredPopups).slice(0, maxVis);
        }
    }

    function dismissPopupOnly(notifId) {
        const list = popupNotifications || [];
        if (list.length === 0) return;
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (p && p.id !== notifId) {
                next.push(p);
            }
        }
        if (next.length === 0) {
            popupHovered = false;
        }
        popupNotifications = next;
    }

    function clearPopupOnlyAll() {
        popupHovered = false;
        popupNotifications = [];
    }

    function dismissAndRemovePopup(notifId) {
        dismissPopupOnly(notifId);
        dismissNotification(notifId);
    }

    function recomputeUnreadNotifications() {
        const list = notificationsList || [];
        let c = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].unread) c++;
        }
        unreadNotificationCount = c;
    }

    function markAllNotificationsRead() {
        const list = notificationsList || [];
        if (list.length === 0) {
            unreadNotificationCount = 0;
            return;
        }
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            next.push({
                id: it.id,
                appName: it.appName,
                desktopEntry: it.desktopEntry || "",
                appIconSource: it.appIconSource,
                summary: it.summary,
                body: it.body,
                urgency: it.urgency,
                timeText: it.timeText,
                unread: false,
                hasDefaultAction: Boolean(it.hasDefaultAction),
                actions: it.actions,
                rawNotif: it.rawNotif
            });
        }
        notificationsList = next;
        unreadNotificationCount = 0;
    }

    function dismissNotification(notifId) {
        dismissPopupOnly(notifId);
        const list = notificationsList || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            if (it.id === notifId) {
                if (it.rawNotif && it.rawNotif.tracked) {
                    try { it.rawNotif.dismiss(); } catch (e) {}
                }
            } else {
                next.push(it);
            }
        }
        notificationsList = next;
        recomputeUnreadNotifications();
    }

    // Tras invoke(), Quickshell cierra automáticamente notificaciones !resident al terminar ActivationToken+ActionInvoked.
    function removeNotificationAfterInvoke(notifId) {
        dismissPopupOnly(notifId);
        const list = notificationsList || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            if (it.id === notifId) {
                if (it.rawNotif && it.rawNotif.resident) {
                    next.push({
                        id: it.id,
                        appName: it.appName,
                        desktopEntry: it.desktopEntry || "",
                        appIconSource: it.appIconSource,
                        summary: it.summary,
                        body: it.body,
                        urgency: it.urgency,
                        timeText: it.timeText,
                        unread: false,
                        hasDefaultAction: Boolean(it.hasDefaultAction),
                        actions: it.actions,
                        rawNotif: it.rawNotif
                    });
                }
            } else {
                next.push(it);
            }
        }
        notificationsList = next;
        recomputeUnreadNotifications();
    }

    property var _pendingNotifHandoffs: []
    property var _notifHandoffTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: svc._flushPendingNotifHandoffs()
    }

    function _flushPendingNotifHandoffs() {
        const queue = (_pendingNotifHandoffs || []).slice();
        _pendingNotifHandoffs = [];
        for (let i = 0; i < queue.length; i++) {
            const entry = queue[i];
            if (!entry) continue;
            if (theme.activeOverlay === "sub_notifications") {
                theme.activeOverlay = "none";
            }
            if (entry.invokedDBus) {
                removeNotificationAfterInvoke(entry.notifId);
            } else {
                dismissPopupOnly(entry.notifId);
            }
            if (entry.targetItem) {
                focusNotificationApp(entry.targetItem);
            }
        }
    }

    function clearAllNotifications() {
        popupHovered = false;
        popupNotifications = [];
        const list = notificationsList || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].rawNotif && list[i].rawNotif.tracked) {
                try { list[i].rawNotif.dismiss(); } catch (e) {}
            }
        }
        notificationsList = [];
        unreadNotificationCount = 0;
    }

    function focusNotificationApp(it) {
        if (!it) return;
        const deRaw = String(it.desktopEntry || "").toLowerCase().trim();
        const appRaw = String(it.appName || "").toLowerCase().trim();
        const query = (deRaw + " " + appRaw).trim();
        const isDiscordFamily = query.indexOf("vesktop") !== -1
            || query.indexOf("discord") !== -1
            || query.indexOf("equibop") !== -1
            || query.indexOf("legcord") !== -1
            || query.indexOf("webcord") !== -1;

        const deNoExt = deRaw.replace(/\.desktop$/i, "");
        const fullDeKey = deNoExt.replace(/[^a-z0-9._-]/g, "");
        let targetKey = deNoExt.length > 0 ? deNoExt : appRaw.replace(/\.desktop$/i, "");
        if (isDiscordFamily) {
            targetKey = "vesktop";
        } else if (targetKey.indexOf(".") !== -1) {
            targetKey = targetKey.split(".").pop();
        }
        targetKey = targetKey.replace(/[^a-z0-9._-]/g, "");
        if (!targetKey || targetKey === "nimboshell" || targetKey === "nimbo-shell" || targetKey === "nimboseguridad" || targetKey === "sistema") return;

        const safeKey = theme.escapeLuaString(targetKey);
        const safeFullKey = theme.escapeLuaString(fullDeKey);

        const tls = theme.waylandToplevels || [];
        let matchedTl = null;
        let pipFallbackTl = null;
        for (let i = 0; i < tls.length; i++) {
            const tl = tls[i];
            if (!tl) continue;
            const aId = (tl.appId || "").toLowerCase();
            const tStr = (tl.title || "").toLowerCase();
            const isMatch = (fullDeKey.length > 0 && aId === fullDeKey) ||
                (aId.length > 0 && aId === targetKey) ||
                (targetKey.length >= 3 && aId.length >= 3 && (aId.indexOf(targetKey) !== -1 || targetKey.indexOf(aId) !== -1)) ||
                (isDiscordFamily && (aId === "vesktop" || aId === "discord" || aId === "equibop" || aId === "legcord" || aId === "webcord" || (aId.length === 0 && tStr.indexOf("discord") !== -1)));
            if (isMatch) {
                const isPip = (tStr === "picture-in-picture" || tStr === "picture in picture" || tStr === "imagen en imagen" || tStr === "imagen-en-imagen");
                if (!isPip) {
                    matchedTl = tl;
                    break;
                } else if (!pipFallbackTl) {
                    pipFallbackTl = tl;
                }
            }
        }
        const chosenTl = matchedTl || pipFallbackTl;
        if (chosenTl) {
            try { chosenTl.activate(); } catch (e) {}
        }

        Quickshell.execDetached([
            "hyprctl", "eval",
            "local key = '" + safeKey + "' " +
            "local full_key = '" + safeFullKey + "' " +
            "local is_discord = " + (isDiscordFamily ? "true" : "false") + " " +
            "local wins = hl.get_windows() or {} " +
            "local chosen = nil " +
            "local pip_fallback = nil " +
            "local function is_pip_title(w) " +
            "  local tl = tostring(w.title or ''):lower() " +
            "  local itl = tostring(w.initial_title or ''):lower() " +
            "  return tl == 'picture-in-picture' or tl == 'picture in picture' or tl == 'imagen en imagen' or tl == 'imagen-en-imagen' " +
            "      or itl == 'picture-in-picture' or itl == 'picture in picture' or itl == 'imagen en imagen' or itl == 'imagen-en-imagen' " +
            "end " +
            "for _, w in ipairs(wins) do " +
            "  local c = tostring(w.class or ''):lower() " +
            "  local ic = tostring(w.initial_class or ''):lower() " +
            "  local cn = c:gsub('[_%s]+', '-') " +
            "  local icn = ic:gsub('[_%s]+', '-') " +
            "  local exact = (c ~= '' and (c == key or (full_key ~= '' and c == full_key))) " +
            "             or (ic ~= '' and (ic == key or (full_key ~= '' and ic == full_key))) " +
            "             or (cn ~= '' and (cn == key or (full_key ~= '' and cn == full_key))) " +
            "             or (icn ~= '' and (icn == key or (full_key ~= '' and icn == full_key))) " +
            "  local not_ag_mismatch = not ((key == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or (key == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
            "  local sub = (#key >= 3 and ((#cn >= 3 and (cn:find(key, 1, true) ~= nil or key:find(cn, 1, true) ~= nil)) or (#icn >= 3 and (icn:find(key, 1, true) ~= nil or key:find(icn, 1, true) ~= nil)))) " +
            "  local vmatch = (is_discord and (c == 'vesktop' or ic == 'vesktop' or c == 'discord' or ic == 'discord' or c == 'equibop' or ic == 'equibop' or c == 'legcord' or ic == 'legcord' or c == 'webcord' or ic == 'webcord')) " +
            "  if exact or (not_ag_mismatch and sub) or vmatch then " +
            "    if not is_pip_title(w) then chosen = w; break elseif not pip_fallback then pip_fallback = w end " +
            "  end " +
            "end " +
            "if not chosen then " +
            "  for _, w in ipairs(wins) do " +
            "    local c = tostring(w.class or ''):lower() " +
            "    local ic = tostring(w.initial_class or ''):lower() " +
            "    local t = tostring(w.initial_title or w.title or ''):lower() " +
            "    local matched = false " +
            "    if c == '' and ic == '' and #key >= 3 and t:find(key, 1, true) ~= nil then matched = true end " +
            "    if is_discord and c ~= 'floorp' and c ~= 'firefox' and c ~= 'zen' and c ~= 'chromium' and c ~= 'brave' and tostring(w.title or ''):lower():find('discord', 1, true) ~= nil then matched = true end " +
            "    if matched then " +
            "      if not is_pip_title(w) then chosen = w; break elseif not pip_fallback then pip_fallback = w end " +
            "    end " +
            "  end " +
            "end " +
            "if not chosen then chosen = pip_fallback end " +
            "if chosen then " +
            "  local wsname = chosen.workspace and tostring(chosen.workspace.name or '') or '' " +
            "  local sp = hl.get_active_special_workspace() " +
            "  if wsname:sub(1, 8) == 'special:' then " +
            "    if sp and sp.name and sp.name ~= '' and sp.name ~= wsname then " +
            "      local prev_sp = sp.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    if not (sp and sp.name == wsname) then " +
            "      local dst_sp = wsname:sub(9) " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(dst_sp == 'special' and nil or dst_sp)) " +
            "    end " +
            "  elseif chosen.workspace and chosen.workspace.id and chosen.workspace.id > 0 then " +
            "    if sp and sp.name and sp.name ~= '' then " +
            "      local prev_sp = sp.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    hl.dispatch(hl.dsp.focus({ workspace = chosen.workspace.id })) " +
            "  end " +
            "  hl.dispatch(hl.dsp.focus({ window = chosen })) " +
            "end"
        ]);
    }

    function activateNotification(notifId) {
        const list = notificationsList || [];
        let targetItem = null;
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (it && it.id === notifId) {
                targetItem = it;
                break;
            }
        }
        if (!targetItem) {
            dismissPopupOnly(notifId);
            return;
        }

        const appStr = String(targetItem.appName || "").toLowerCase().trim();
        const deskStr = String(targetItem.desktopEntry || "").toLowerCase().trim();
        const isInternal = (!appStr && !deskStr)
            || appStr === "nimbo shell"
            || appStr === "nimbo seguridad"
            || appStr === "sistema"
            || deskStr === "nimbo-shell"
            || deskStr === "nimboshell"
            || deskStr === "sistema";

        let defAct = null;
        const rn = targetItem.rawNotif;
        if (rn && rn.tracked) {
            const liveActs = rn.actions || [];
            for (let i = 0; i < liveActs.length; i++) {
                const a = liveActs[i];
                if (a && String(a.identifier) === "default") {
                    defAct = a;
                    break;
                }
            }
            if (!defAct && liveActs.length === 1 && (targetItem.actions || []).length === 0) {
                defAct = liveActs[0];
            }
        }

        if (isInternal && !defAct) {
            dismissPopupOnly(notifId);
            if (theme.activeOverlay !== "sub_notifications") {
                theme.toggleOverlay("sub_notifications");
            }
            return;
        }

        if (defAct) {
            // Invocar primero con LayerSurface viva para que xdg_activation_v1 y ActionInvoked se emitan antes de ocultar el popup/panel.
            try {
                defAct.invoke();
            } catch (e) {}
            const q = (_pendingNotifHandoffs || []).slice();
            q.push({ notifId: notifId, targetItem: targetItem, invokedDBus: true });
            _pendingNotifHandoffs = q;
            _notifHandoffTimer.restart();
            return;
        }

        if (theme.activeOverlay === "sub_notifications") {
            theme.activeOverlay = "none";
        }
        dismissPopupOnly(notifId);
        focusNotificationApp(targetItem);
    }

    function activateLatestNotification() {
        const list = notificationsList || [];
        if (list.length > 0 && list[0]) {
            activateNotification(list[0].id);
            return "ok";
        }
        return "empty";
    }

    function invokeNotificationAction(notifId, actionIdx) {
        const list = notificationsList || [];
        let targetItem = null;
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (it && it.id === notifId) {
                targetItem = it;
                break;
            }
        }
        if (!targetItem) return;

        const acts = targetItem.actions || [];
        if (acts.length === 0) {
            activateNotification(notifId);
            return;
        }

        const chosenIdx = (actionIdx !== undefined && actionIdx >= 0 && actionIdx < acts.length) ? actionIdx : 0;
        const chosen = acts[chosenIdx];
        let invoked = false;
        if (chosen && chosen.rawAction && targetItem.rawNotif && targetItem.rawNotif.tracked) {
            try {
                chosen.rawAction.invoke();
                invoked = true;
            } catch (e) {}
        }

        if (invoked) {
            const q = (_pendingNotifHandoffs || []).slice();
            q.push({ notifId: notifId, targetItem: targetItem, invokedDBus: true });
            _pendingNotifHandoffs = q;
            _notifHandoffTimer.restart();
        } else {
            if (theme.activeOverlay === "sub_notifications") {
                theme.activeOverlay = "none";
            }
            focusNotificationApp(targetItem);
            dismissNotification(notifId);
        }
    }

    function toggleDnd() {
        dndActive = !dndActive;
    }

    function sendTestNotification(urgency) {
        const isCrit = (urgency === "critical");
        if (isCrit) {
            Quickshell.execDetached([
                "sh", "-c",
                "if command -v notify-send >/dev/null 2>&1; then " +
                "notify-send -u critical -a 'Nimbo Seguridad' -i 'dialog-warning' 'Alerta Crítica de Prueba' 'Canal prioritario D-Bus y síntesis acústica verificados.'; " +
                "else " +
                "gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.Notify 'Nimbo Seguridad' 0 'dialog-warning' 'Alerta Crítica de Prueba' 'Canal prioritario D-Bus y síntesis acústica verificados.' '[]' '{\"urgency\": <byte 2>}' 8500 >/dev/null 2>&1; " +
                "fi"
            ]);
            return;
        }
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v notify-send >/dev/null 2>&1; then " +
            "notify-send -a 'Nimbo Shell' -i 'preferences-system' 'Centro de Notificaciones' 'Las notificaciones D-Bus del sistema están conectadas en tiempo real.'; " +
            "else " +
            "gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.Notify 'Nimbo Shell' 0 'preferences-system' 'Centro de Notificaciones' 'Las notificaciones D-Bus del sistema están conectadas en tiempo real.' '[]' '{}' 5000 >/dev/null 2>&1; " +
            "fi"
        ]);
    }

}
