import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 0. APLICACIONES PREDETERMINADAS CONFIGURABLES DE LA BARRA Y ESCRITORIO
    // =========================================================================
    property string defaultFilesCmd: "thunar"
    property string defaultTerminalCmd: "kitty"
    property string defaultBrowserCmd: "firefox"
    property string defaultCodeCmd: "kitty -e vim"
    property string defaultMusicCmd: "vlc"
    property string defaultChatCmd: ""

    onDefaultFilesCmdChanged: { if (theme) theme.scheduleSaveConfig(); }
    onDefaultTerminalCmdChanged: { if (theme) theme.scheduleSaveConfig(); }
    onDefaultBrowserCmdChanged: { if (theme) theme.scheduleSaveConfig(); }
    onDefaultCodeCmdChanged: { if (theme) theme.scheduleSaveConfig(); }
    onDefaultMusicCmdChanged: { if (theme) theme.scheduleSaveConfig(); }
    onDefaultChatCmdChanged: { if (theme) theme.scheduleSaveConfig(); }

    readonly property var appOptions: ({
        "archivos": [
            { label: "Thunar",   cmd: "thunar" },
            { label: "Dolphin",  cmd: "dolphin" },
            { label: "Nautilus", cmd: "nautilus" },
            { label: "Nemo",     cmd: "nemo" },
            { label: "Yazi",     cmd: "kitty -e yazi" }
        ],
        "terminal": [
            { label: "Kitty",          cmd: "kitty" },
            { label: "Alacritty",      cmd: "alacritty" },
            { label: "Foot",           cmd: "foot" },
            { label: "Konsole",        cmd: "konsole" },
            { label: "GNOME Terminal", cmd: "gnome-terminal" }
        ],
        "navegador": [
            { label: "Firefox",     cmd: "firefox" },
            { label: "Chromium",    cmd: "chromium" },
            { label: "Brave",       cmd: "brave" },
            { label: "Vivaldi",     cmd: "vivaldi-stable" },
            { label: "Floorp",      cmd: "floorp" },
            { label: "Zen Browser", cmd: "zen-browser" }
        ],
        "codigo": [
            { label: "Vim",      cmd: "kitty -e vim" },
            { label: "Neovim",   cmd: "kitty -e nvim" },
            { label: "VS Code",  cmd: "code" },
            { label: "VSCodium", cmd: "codium" },
            { label: "Zed",      cmd: "zeditor" }
        ],
        "musica": [
            { label: "VLC",           cmd: "vlc" },
            { label: "Rhythmbox",     cmd: "rhythmbox" },
            { label: "Elisa",         cmd: "elisa" },
            { label: "Amberol",       cmd: "amberol" },
            { label: "Spotify",       cmd: "spotify" },
            { label: "YouTube Music", cmd: "xdg-open https://music.youtube.com" }
        ],
        "chat": [
            { label: "Discord",  cmd: "discord" },
            { label: "Telegram", cmd: "telegram-desktop" },
            { label: "Element",  cmd: "element-desktop" },
            { label: "WhatsApp", cmd: "xdg-open https://web.whatsapp.com" },
            { label: "Vesktop",  cmd: "vesktop" }
        ]
    })

    function normalizeAppCommand(rawCmd) {
        return (rawCmd || "").trim();
    }

    function extractCmdToken(rawCmd) {
        const s = (rawCmd || "").trim();
        if (!s) return "";
        const parts = s.split(/\s+/);
        let idx = 0;
        const wrappers = {
            "env": true, "prime-run": true, "gamemoderun": true,
            "mangohud": true, "nohup": true, "setsid": true, "exec": true
        };
        const shellsAndTerms = {
            "kitty": true, "alacritty": true, "foot": true, "wezterm": true,
            "sh": true, "bash": true, "zsh": true
        };
        const fpValFlags = {
            "--arch": true, "--command": true, "--cwd": true, "--branch": true,
            "--runtime": true, "--runtime-version": true, "--installation": true,
            "--commit": true, "--runtime-commit": true, "--parent-pid": true,
            "--app-path": true, "--usr-path": true, "--share": true, "--unshare": true,
            "--socket": true, "--nosocket": true, "--device": true, "--nodevice": true,
            "--filesystem": true, "--nofilesystem": true, "--env": true,
            "--own-name": true, "--talk-name": true, "--system-own-name": true, "--system-talk-name": true
        };

        while (idx < parts.length) {
            let cur = parts[idx].replace(/^["']|["']$/g, "");
            if (cur === "@@u" || cur === "@@" || /^%[fFuUdDnNickvm]$/.test(cur)) {
                idx++;
                continue;
            }
            if (cur.indexOf("/") !== -1 && cur.indexOf("=") === -1) {
                cur = cur.split("/").pop();
            }
            const curLow = cur.toLowerCase();
            if (!curLow) {
                idx++;
                continue;
            }
            if (wrappers[curLow]) {
                idx++;
                continue;
            }
            if (cur.indexOf("=") !== -1 && cur.indexOf("-") !== 0) {
                idx++;
                continue;
            }
            if (curLow === "flatpak") {
                idx++;
                while (idx < parts.length) {
                    const fpPre = parts[idx].replace(/^["']|["']$/g, "");
                    if (fpPre.indexOf("-") === 0) {
                        idx++;
                        continue;
                    }
                    break;
                }
                if (idx < parts.length && parts[idx].replace(/^["']|["']$/g, "").toLowerCase() === "run") {
                    idx++;
                    while (idx < parts.length) {
                        const fpArg = parts[idx].replace(/^["']|["']$/g, "");
                        if (!fpArg || fpArg === "@@u" || fpArg === "@@" || /^%[fFuUdDnNickvm]$/.test(fpArg)) {
                            idx++;
                            continue;
                        }
                        if (fpArg === "--") {
                            idx++;
                            break;
                        }
                        if (fpArg.indexOf("-") === 0) {
                            if (fpArg.indexOf("=") === -1 && fpValFlags[fpArg.toLowerCase()] && idx + 1 < parts.length) {
                                idx += 2;
                            } else {
                                idx++;
                            }
                            continue;
                        }
                        return fpArg.toLowerCase();
                    }
                }
                return "flatpak";
            }
            if (shellsAndTerms[curLow]) {
                let foundExecFlag = -1;
                for (let j = idx + 1; j < parts.length - 1; j++) {
                    if (parts[j] === "-e" || parts[j] === "-c") {
                        foundExecFlag = j;
                        break;
                    }
                }
                if (foundExecFlag !== -1) {
                    idx = foundExecFlag + 1;
                    continue;
                }
            }
            return curLow;
        }
        return "";
    }

    function getDefaultCommand(slotId) {
        if (slotId === "archivos") return normalizeAppCommand(defaultFilesCmd);
        if (slotId === "terminal") return normalizeAppCommand(defaultTerminalCmd);
        if (slotId === "navegador") return normalizeAppCommand(defaultBrowserCmd);
        if (slotId === "codigo") return normalizeAppCommand(defaultCodeCmd);
        if (slotId === "musica") return normalizeAppCommand(defaultMusicCmd);
        if (slotId === "chat") return normalizeAppCommand(defaultChatCmd);
        return "";
    }

    function isPresetCommand(slotId, cmd) {
        const clean = normalizeAppCommand(cmd);
        const tok = extractCmdToken(clean);
        const opts = appOptions[slotId] || [];
        for (let i = 0; i < opts.length; i++) {
            if (opts[i].cmd === clean) return true;
            if (tok.length > 0 && tok !== "xdg-open" && extractCmdToken(opts[i].cmd) === tok) return true;
        }
        return false;
    }

    function findDesktopAppByCommand(cmd) {
        const clean = normalizeAppCommand(cmd);
        if (!clean) return null;
        const tok = extractCmdToken(clean);
        const catalog = desktopApps || [];
        for (let i = 0; i < catalog.length; i++) {
            const it = catalog[i];
            if (!it) continue;
            if (normalizeAppCommand(it.execClean) === clean) return it;
        }
        if (tok.length > 0) {
            for (let j = 0; j < catalog.length; j++) {
                const it2 = catalog[j];
                if (!it2) continue;
                const itTok = extractCmdToken(it2.execClean || "");
                const idLow = (it2.id || "").toLowerCase();
                const idTail = idLow.indexOf(".") !== -1 ? idLow.split(".").pop() : idLow;
                if (itTok === tok || it2.nameLower === tok || idLow === tok || idTail === tok) {
                    return it2;
                }
            }
        }
        return null;
    }

    function getDefaultLabel(slotId) {
        const cmd = getDefaultCommand(slotId);
        const tok = extractCmdToken(cmd);
        const opts = appOptions[slotId] || [];
        for (let i = 0; i < opts.length; i++) {
            if (opts[i].cmd === cmd || (tok.length > 0 && tok !== "xdg-open" && extractCmdToken(opts[i].cmd) === tok)) {
                return opts[i].label;
            }
        }
        const matched = findDesktopAppByCommand(cmd);
        if (matched && matched.title) return matched.title;
        if (tok.length > 0) return tok.charAt(0).toUpperCase() + tok.slice(1);
        return cmd;
    }

    function getDefaultIconSource(slotId) {
        const cmd = getDefaultCommand(slotId);
        const matched = findDesktopAppByCommand(cmd);
        if (matched && matched.iconSource) return matched.iconSource;
        const tok = extractCmdToken(cmd);
        if (tok.length > 0 && theme) return theme.resolveAppIdToIcon(tok);
        return "";
    }

    function syncSystemDefaultApp(slotId, cmd) {
        let sysSlot = "";
        if (slotId === "navegador") sysSlot = "browser";
        else if (slotId === "archivos") sysSlot = "files";
        else if (slotId === "terminal") sysSlot = "terminal";
        else if (slotId === "codigo") sysSlot = "code";
        else return;

        const cleanCmd = normalizeAppCommand(cmd);
        if (!cleanCmd) return;

        const matched = findDesktopAppByCommand(cleanCmd);
        let desktopHint = "";
        if (matched && matched.id) {
            const rawId = String(matched.id).trim();
            if (rawId.length > 0 && rawId.indexOf("userapp-") !== 0) {
                desktopHint = /\.desktop$/i.test(rawId) ? rawId : (rawId + ".desktop");
            }
        }

        Quickshell.execDetached([
            "sh", "-c",
            "NIMBO_BIN=\"\"; " +
            "if [ -x \"$HOME/.local/bin/nimbo\" ]; then NIMBO_BIN=\"$HOME/.local/bin/nimbo\"; " +
            "elif command -v nimbo >/dev/null 2>&1; then NIMBO_BIN=$(command -v nimbo); fi; " +
            "if [ -n \"$NIMBO_BIN\" ]; then " +
            "  if [ -n \"$3\" ]; then " +
            "    \"$NIMBO_BIN\" config sync-apps --slot \"$1\" --cmd \"$2\" --desktop-hint \"$3\" >/dev/null 2>&1 || true; " +
            "  else " +
            "    \"$NIMBO_BIN\" config sync-apps --slot \"$1\" --cmd \"$2\" >/dev/null 2>&1 || true; " +
            "  fi; " +
            "elif [ \"$1\" = \"browser\" ] && [ -n \"$3\" ]; then " +
            "  env -u BROWSER xdg-settings set default-web-browser \"$3\" >/dev/null 2>&1 || true; " +
            "  xdg-mime default \"$3\" x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml >/dev/null 2>&1 || true; " +
            "fi",
            "--",
            sysSlot,
            cleanCmd,
            desktopHint
        ]);
    }

    function setDefaultApp(slotId, nextCmd) {
        if (!nextCmd) return;
        const normalized = normalizeAppCommand(nextCmd);
        if (slotId === "archivos") defaultFilesCmd = normalized;
        else if (slotId === "terminal") defaultTerminalCmd = normalized;
        else if (slotId === "navegador") defaultBrowserCmd = normalized;
        else if (slotId === "codigo") defaultCodeCmd = normalized;
        else if (slotId === "musica") defaultMusicCmd = normalized;
        else if (slotId === "chat") defaultChatCmd = normalized;
        syncSystemDefaultApp(slotId, normalized);
    }

    function escapeLuaString(s) {
        return String(s === undefined || s === null ? "" : s)
            .replace(/\0/g, "")
            .replace(/\\/g, "\\\\")
            .replace(/'/g, "\\'")
            .replace(/"/g, "\\\"")
            .replace(/\n/g, "\\n")
            .replace(/\r/g, "\\r")
            .replace(/\]\]/g, "]\\093");
    }

    function cleanDesktopExec(rawExecStr) {
        let s = String(rawExecStr || "").replace(/[\0\x01\r\n]/g, "").replace(/%%/g, "\x01");
        if (!s) return "";
        s = s.replace(/(?:^|\s+)(?:"%[fFuUdDnNickvm]"|'%[fFuUdDnNickvm]'|%[fFuUdDnNickvm]|"@@u"|'@@u'|@@u|"@@"|'@@'|@@)(?=\s|$)/g, "");
        s = s.replace(/%[fFuUdDnNickvm]/g, "").replace(/\x01/g, "%").replace(/\s+/g, " ").trim();
        return normalizeAppCommand(s);
    }

    function tokenizeCommandArgs(cmdStr) {
        const s = String(cmdStr || "").replace(/[\0\x01\r\n]/g, "").replace(/%%/g, "\x01").trim();
        if (!s) return [];
        const rawTokens = [];
        let cur = "";
        let inToken = false;
        let quote = "";
        for (let i = 0; i < s.length; i++) {
            const ch = s[i];
            if (quote === "'") {
                if (ch === "'") {
                    quote = "";
                } else {
                    cur += ch;
                }
                inToken = true;
            } else if (quote === "\"") {
                if (ch === "\"") {
                    quote = "";
                } else if (ch === "\\" && i + 1 < s.length) {
                    const nx = s[i + 1];
                    if (nx === "\"" || nx === "\\" || nx === "$" || nx === "`") {
                        cur += nx;
                        i++;
                    } else {
                        cur += ch;
                    }
                } else {
                    cur += ch;
                }
                inToken = true;
            } else {
                if (ch === "'" || ch === "\"") {
                    quote = ch;
                    inToken = true;
                } else if (ch === "\\" && i + 1 < s.length) {
                    cur += s[++i];
                    inToken = true;
                } else if (/\s/.test(ch)) {
                    if (inToken) {
                        rawTokens.push(cur);
                        cur = "";
                        inToken = false;
                    }
                } else {
                    cur += ch;
                    inToken = true;
                }
            }
        }
        if (inToken) rawTokens.push(cur);
        const tokens = [];
        for (let t = 0; t < rawTokens.length; t++) {
            let tok = rawTokens[t];
            if (tok === "@@u" || tok === "@@" || /^%[fFuUdDnNickvm]$/.test(tok)) {
                continue;
            }
            tok = tok.replace(/%[fFuUdDnNickvm]/g, "").replace(/\x01/g, "%");
            if (tok.length > 0) {
                tokens.push(tok);
            }
        }
        if (tokens.length > 0 && tokens[0].indexOf("~/") === 0) {
            const baseHome = theme ? theme.homeDir : (Quickshell.env("HOME") || "");
            tokens[0] = baseHome + tokens[0].substring(1);
        }
        if (tokens.length > 1 && /^[A-Za-z_][A-Za-z0-9_]*=/.test(tokens[0])) {
            tokens.unshift("env");
        }
        return tokens;
    }

    function isSteamIdentifier(rawVal) {
        const s = String(rawVal || "").trim().toLowerCase();
        if (!s || s.indexOf("waywallen") !== -1 || s.indexOf("steam_app_") !== -1 || s.indexOf("steam-app-") !== -1) return false;
        if (s === "steam" || s === "steam-runtime" || s === "steam-native") return true;
        if (s.indexOf("notificationitem/steam") !== -1) return true;
        const slashTail = s.indexOf("/") !== -1 ? s.split("/").pop() : s;
        if (slashTail === "steam" || slashTail === "steam-runtime" || slashTail === "steam-native") return true;
        const dotTail = slashTail.indexOf(".") !== -1 ? slashTail.split(".").pop() : slashTail;
        return dotTail === "steam";
    }

    function shutdownSteamCleanly() {
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "STEAM_CFG=\"${HOME}/.steam\"; " +
            "REMOTE=\"${STEAM_CFG}/root/ubuntu12_32/steam-runtime/amd64/usr/bin/steam-runtime-steam-remote\"; " +
            "UID_NUM=\"$(id -u)\"; " +
            "if [ -p \"${STEAM_CFG}/steam.pipe\" ] && [ -x \"$REMOTE\" ]; then " +
            "  timeout 3 \"$REMOTE\" -shutdown >/dev/null 2>&1 || true; " +
            "  i=0; " +
            "  while [ \"$i\" -lt 24 ]; do " +
            "    if ! pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 && ! pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1; then " +
            "      exit 0; " +
            "    fi; " +
            "    sleep 0.25; " +
            "    i=$((i + 1)); " +
            "  done; " +
            "fi; " +
            "if pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x srt-logger >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1; then " +
            "  pkill -u \"$UID_NUM\" -TERM -x steam >/dev/null 2>&1 || true; " +
            "  pkill -u \"$UID_NUM\" -TERM -x steamwebhelper >/dev/null 2>&1 || true; " +
            "  pkill -u \"$UID_NUM\" -TERM -x srt-logger >/dev/null 2>&1 || true; " +
            "  pkill -u \"$UID_NUM\" -TERM -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1 || true; " +
            "  sleep 0.5; " +
            "  if pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x srt-logger >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1; then " +
            "    pkill -u \"$UID_NUM\" -KILL -x steam >/dev/null 2>&1 || true; " +
            "    pkill -u \"$UID_NUM\" -KILL -x steamwebhelper >/dev/null 2>&1 || true; " +
            "    pkill -u \"$UID_NUM\" -KILL -x srt-logger >/dev/null 2>&1 || true; " +
            "    pkill -u \"$UID_NUM\" -KILL -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1 || true; " +
            "    sleep 0.2; " +
            "  fi; " +
            "fi; " +
            "rm -f \"${STEAM_CFG}/steam.pid\" \"${HOME}/.local/share/Steam/steam.pid\" " +
            "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonLock\" " +
            "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonSocket\" " +
            "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonCookie\"",
            "sh"
        ]);
    }

    function executeAppCommand(rawCmd, extraArg) {
        const cmd = normalizeAppCommand(rawCmd);
        if (!cmd) return;
        const tok = extractCmdToken(cmd);
        const arg = String(extraArg || "").replace(/[\0\r\n]/g, "");
        const argv = tokenizeCommandArgs(cmd);
        if (argv.length === 0) return;
        const tokLow = tok.toLowerCase();
        if (tokLow === "steam" || tokLow === "steam-runtime" || tokLow === "steam-native") {
            const steamArgs = argv.slice();
            if (arg.length > 0 && arg !== "--new-window") {
                steamArgs.push(arg);
            }
            Quickshell.execDetached([
                "sh", "-c",
                "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
                "STEAM_CMD=\"$1\"; shift; " +
                "STEAM_CFG=\"${HOME}/.steam\"; " +
                "REMOTE=\"${STEAM_CFG}/root/ubuntu12_32/steam-runtime/amd64/usr/bin/steam-runtime-steam-remote\"; " +
                "UID_NUM=\"$(id -u)\"; " +
                "if [ -p \"${STEAM_CFG}/steam.pipe\" ] && [ -x \"$REMOTE\" ]; then " +
                "  if [ \"$#\" -gt 0 ]; then " +
                "    timeout 2 \"$REMOTE\" \"$@\" >/dev/null 2>&1; RC=$?; " +
                "  else " +
                "    timeout 2 \"$REMOTE\" \"steam://open/main\" >/dev/null 2>&1; RC=$?; " +
                "  fi; " +
                "  if [ \"$RC\" -eq 0 ]; then " +
                "    i=0; " +
                "    while [ \"$i\" -lt 35 ]; do " +
                "      if hyprctl clients -j 2>/dev/null | awk '/^    \"address\":/ { mapped=0; hidden=0; is_steam=0 } /\"mapped\":[[:space:]]*true/ { mapped=1 } /\"hidden\":[[:space:]]*true/ { hidden=1 } /\"class\":[[:space:]]*\"steam\"/ { is_steam=1 } /\"title\":/ { t=$0; sub(/^[^:]*:[[:space:]]*\"/, \"\", t); sub(/\",?[[:space:]]*$/, \"\", t); if (is_steam && mapped && !hidden && t != \"\" && t != \"Friends List\" && t != \"Lista de amigos\" && t != \"Apagar\") { found=1; exit 0 } } END { exit !found }'; then " +
                "        break; " +
                "      fi; " +
                "      sleep 0.15; " +
                "      i=$((i + 1)); " +
                "    done; " +
                "    hyprctl eval \"local wins = hl.get_windows() or {}; local fallback = nil; local chosen = nil; for _, w in ipairs(wins) do local c = tostring(w.class or ''):lower(); local ic = tostring(w.initial_class or ''):lower(); local t = tostring(w.title or ''); if (c == 'steam' or ic == 'steam') and t ~= '' then if t ~= 'Apagar' and t ~= 'Friends List' and t ~= 'Lista de amigos' then chosen = w; break elseif not fallback then fallback = w end end end; chosen = chosen or fallback; if chosen then local wsname = chosen.workspace and tostring(chosen.workspace.name or '') or ''; local active_spec = hl.get_active_special_workspace(); if wsname:sub(1, 8) == 'special:' then if active_spec and active_spec.name and active_spec.name ~= '' and active_spec.name ~= wsname then local prev_sp = active_spec.name:gsub('^special:', ''); hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) end; if not (active_spec and active_spec.name == wsname) then local dst_sp = wsname:sub(9); hl.dispatch(hl.dsp.workspace.toggle_special(dst_sp == 'special' and nil or dst_sp)) end elseif chosen.workspace and chosen.workspace.id and chosen.workspace.id > 0 then if active_spec and active_spec.name and active_spec.name ~= '' then local prev_sp = active_spec.name:gsub('^special:', ''); hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) end; hl.dispatch(hl.dsp.focus({ workspace = chosen.workspace.id })) end; hl.dispatch(hl.dsp.focus({ window = chosen })) end\" >/dev/null 2>&1 || true; " +
                "    exit 0; " +
                "  fi; " +
                "fi; " +
                "if ps -u \"$UID_NUM\" -o comm=,etimes= 2>/dev/null | awk '$1 == \"steam\" && ($2 + 0) < 15 { found = 1 } END { exit !found }'; then " +
                "  exit 0; " +
                "fi; " +
                "if pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x srt-logger >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1; then " +
                "  pkill -u \"$UID_NUM\" -TERM -x steam >/dev/null 2>&1 || true; " +
                "  pkill -u \"$UID_NUM\" -TERM -x steamwebhelper >/dev/null 2>&1 || true; " +
                "  pkill -u \"$UID_NUM\" -TERM -x srt-logger >/dev/null 2>&1 || true; " +
                "  pkill -u \"$UID_NUM\" -TERM -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1 || true; " +
                "  sleep 0.4; " +
                "  if pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x srt-logger >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1; then " +
                "    pkill -u \"$UID_NUM\" -KILL -x steam >/dev/null 2>&1 || true; " +
                "    pkill -u \"$UID_NUM\" -KILL -x steamwebhelper >/dev/null 2>&1 || true; " +
                "    pkill -u \"$UID_NUM\" -KILL -x srt-logger >/dev/null 2>&1 || true; " +
                "    pkill -u \"$UID_NUM\" -KILL -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1 || true; " +
                "    sleep 0.2; " +
                "  fi; " +
                "fi; " +
                "rm -f \"${STEAM_CFG}/steam.pid\" \"${HOME}/.local/share/Steam/steam.pid\" " +
                "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonLock\" " +
                "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonSocket\" " +
                "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonCookie\"; " +
                "nohup \"$STEAM_CMD\" \"$@\" </dev/null >/dev/null 2>&1 &",
                "sh"
            ].concat(steamArgs));
            return;
        }
        if (arg === "--new-window") {
            argv.push("--new-window");
        } else if (arg.length > 0) {
            Quickshell.execDetached([
                "sh", "-c",
                "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
                "FILE_ARG=\"$1\"; shift; " +
                "(\"$@\" \"$FILE_ARG\" || kitty -e nvim -- \"$FILE_ARG\" || xdg-open -- \"$FILE_ARG\") </dev/null >/dev/null 2>&1 &",
                "sh",
                arg
            ].concat(argv));
            return;
        }
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nohup \"$@\" </dev/null >/dev/null 2>&1 &",
            "sh"
        ].concat(argv));
    }

    function openNimboConfInEditor() {
        const editorCmd = getDefaultCommand("codigo") || "kitty -e vim";
        if (theme) theme.activeOverlay = "none";
        executeAppCommand(editorCmd, theme ? theme.nimboConfPath : "");
    }

    function cycleDefaultApp(slotId) {
        const opts = appOptions[slotId] || [];
        if (opts.length === 0) return;
        const cur = getDefaultCommand(slotId);
        const curTok = extractCmdToken(cur);
        let idx = 0;
        for (let i = 0; i < opts.length; i++) {
            if (opts[i].cmd === cur || (curTok.length > 0 && extractCmdToken(opts[i].cmd) === curTok)) {
                idx = (i + 1) % opts.length;
                break;
            }
        }
        const nextCmd = opts[idx].cmd;
        setDefaultApp(slotId, nextCmd);
    }

    // =========================================================================
    // 1.5. APLICACIONES EN SEGUNDO PLANO Y BANDEJA DEL SISTEMA (SystemTray + Toplevels)
    // =========================================================================
    readonly property var sysTrayItems: SystemTray.items ? SystemTray.items.values : []

    // Catálogo asíncrono XDG de aplicaciones (.desktop) + resolución C++ vía Quickshell.iconPath
    property var iconLookupMap: ({})
    property var _iconPathMemo: ({})
    property var cachedDesktopAppsRaw: []
    property double _lastDesktopAppsScanMs: 0
    property string _lastDesktopAppsScanJson: ""
    readonly property var rawDesktopAppCatalog: cachedDesktopAppsRaw || []

    readonly property var desktopIconHints: {
        const list = rawDesktopAppCatalog || [];
        const hints = {};
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            if (!e || !e.icon) continue;
            const ic = String(e.icon).trim();
            if (!ic) continue;
            if (e.id) {
                const idStr = String(e.id).trim();
                if (idStr && !hints[idStr]) hints[idStr] = ic;
                const idLow = idStr.toLowerCase();
                if (idLow && !hints[idLow]) hints[idLow] = ic;
            }
            if (e.startupClass) {
                const wmStr = String(e.startupClass).trim();
                if (wmStr && !hints[wmStr]) hints[wmStr] = ic;
                const wmLow = wmStr.toLowerCase();
                if (wmLow && !hints[wmLow]) hints[wmLow] = ic;
            }
            if (e.name) {
                const nmLow = String(e.name).trim().toLowerCase();
                if (nmLow && !hints[nmLow]) hints[nmLow] = ic;
            }
        }
        return hints;
    }

    function refreshDesktopAppsCache() {
        _lastDesktopAppsScanMs = Date.now();
        _iconPathMemo = ({});
        if (!iconCacheLoadProc.running) {
            iconCacheLoadProc.running = true;
        }
        if (!iconResolverProc.running) {
            iconResolverProc.running = true;
        }
    }

    // Carga opcional de mapa de rutas de iconos pre-resueltas si existe apps_cache.json
    property var iconCacheLoadProc: Process {
        running: false
        command: [
            "sh", "-c",
            "for p in \"${XDG_STATE_HOME:-$HOME/.local/state}/nimbo/apps_cache.json\" \"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo/apps_cache.json\"; do " +
            "  if [ -s \"$p\" ]; then cat \"$p\"; exit 0; fi; " +
            "done"
        ]
        stdout: SplitParser {
            id: iconCacheParser
            splitMarker: ""
            property string buf: ""
            onRead: data => { buf += data; }
        }
        onExited: {
            const line = (iconCacheParser.buf || "").trim();
            iconCacheParser.buf = "";
            if (!line) return;
            try {
                const parsed = JSON.parse(line);
                if (parsed && parsed.icons) {
                    svc.iconLookupMap = parsed.icons;
                    svc._iconPathMemo = ({});
                }
                if (parsed && Array.isArray(parsed.entries) && (!svc.cachedDesktopAppsRaw || svc.cachedDesktopAppsRaw.length === 0)) {
                    svc.cachedDesktopAppsRaw = parsed.entries;
                }
            } catch (e) {}
        }
    }

    // Escáner XDG `.desktop` en awk puro (~50ms, 0 Python, deduplicación XDG segura ante overrides en ~/.local/share/applications)
    property var iconResolverProc: Process {
        running: false
        command: [
            "sh", "-c",
            "for d in \"${XDG_DATA_HOME:-$HOME/.local/share}/applications\" " +
            "\"$HOME/.local/share/flatpak/exports/share/applications\" " +
            "\"/var/lib/flatpak/exports/share/applications\" " +
            "\"/usr/local/share/applications\" " +
            "\"/usr/share/applications\"; do " +
            "  [ -d \"$d\" ] && find -L \"$d\" -maxdepth 2 -type f -name '*.desktop' 2>/dev/null; " +
            "done | awk '" +
            "function jesc(s) { gsub(/\\\\/, \"\\\\\\\\\", s); gsub(/\"/, \"\\\\\\\"\", s); gsub(/\\r/, \"\", s); gsub(/\\t/, \"\\\\t\", s); gsub(/\\n/, \"\\\\n\", s); gsub(/[\\001-\\037]/, \"\", s); return s } " +
            "{ f = $0; if (f == \"\") next; id_cur = f; sub(/^.*\\//, \"\", id_cur); sub(/\\.desktop$/, \"\", id_cur); id_low = tolower(id_cur); if (id_cur == \"\" || seen_low[id_low]++) next; " +
            "  in_de = 0; sec = \"\"; etype = \"\"; name_def = \"\"; name_es = \"\"; gen_def = \"\"; gen_es = \"\"; com_def = \"\"; com_es = \"\"; icon_cur = \"\"; wm_cur = \"\"; exec_cur = \"\"; term_cur = \"false\"; nodisp = \"false\"; hidden = \"false\"; cats_cur = \"\"; kws_cur = \"\"; " +
            "  while ((getline line < f) > 0) { " +
            "    if (line ~ /^[ \\t]*#/ || line ~ /^[ \\t\\r]*$/) continue; " +
            "    if (line ~ /^[ \\t]*\\[/) { sec = line; sub(/^[ \\t]*\\[/, \"\", sec); sub(/\\][ \\t\\r]*$/, \"\", sec); if (sec == \"Desktop Entry\") in_de = 1; continue } " +
            "    if (sec != \"Desktop Entry\") continue; " +
            "    eq = index(line, \"=\"); if (eq <= 0) continue; " +
            "    k = substr(line, 1, eq - 1); v = substr(line, eq + 1); gsub(/^[ \\t]+|[ \\t]+$/, \"\", k); gsub(/^[ \\t]+|[ \\t\\r]+$/, \"\", v); " +
            "    if (k == \"Type\") etype = v; " +
            "    else if (k == \"Name\") name_def = v; " +
            "    else if (k ~ /^Name\\[es/) { if (name_es == \"\") name_es = v } " +
            "    else if (k == \"GenericName\") gen_def = v; " +
            "    else if (k ~ /^GenericName\\[es/) { if (gen_es == \"\") gen_es = v } " +
            "    else if (k == \"Comment\") com_def = v; " +
            "    else if (k ~ /^Comment\\[es/) { if (com_es == \"\") com_es = v } " +
            "    else if (k == \"Icon\") icon_cur = v; " +
            "    else if (k == \"StartupWMClass\") wm_cur = v; " +
            "    else if (k == \"Exec\") exec_cur = v; " +
            "    else if (k == \"Terminal\") term_cur = tolower(v); " +
            "    else if (k == \"NoDisplay\") nodisp = tolower(v); " +
            "    else if (k == \"Hidden\") hidden = tolower(v); " +
            "    else if (k == \"Categories\") cats_cur = v; " +
            "    else if (k == \"Keywords\" || k ~ /^Keywords\\[es/) kws_cur = kws_cur \";\" v; " +
            "  } close(f); " +
            "  if (!in_de || nodisp == \"true\" || hidden == \"true\") next; " +
            "  if (etype != \"\" && etype != \"Application\") next; " +
            "  nm = (name_es != \"\") ? name_es : name_def; gsub(/^[ \\t]+|[ \\t]+$/, \"\", nm); if (nm == \"\") next; " +
            "  gn = (gen_es != \"\") ? gen_es : gen_def; cm = (com_es != \"\") ? com_es : com_def; " +
            "  outc = \"\"; n = split(cats_cur, arr, \";\"); for (i = 1; i <= n; i++) if (arr[i] != \"\") outc = outc (outc != \"\" ? \",\" : \"\") \"\\\"\" jesc(arr[i]) \"\\\"\"; " +
            "  outk = \"\"; n = split(kws_cur, arr2, \";\"); for (i = 1; i <= n; i++) if (arr2[i] != \"\") outk = outk (outk != \"\" ? \",\" : \"\") \"\\\"\" jesc(arr2[i]) \"\\\"\"; " +
            "  entries[++ecount] = sprintf(\"{\\\"id\\\":\\\"%s\\\",\\\"name\\\":\\\"%s\\\",\\\"genericName\\\":\\\"%s\\\",\\\"comment\\\":\\\"%s\\\",\\\"icon\\\":\\\"%s\\\",\\\"startupClass\\\":\\\"%s\\\",\\\"execString\\\":\\\"%s\\\",\\\"runInTerminal\\\":%s,\\\"noDisplay\\\":false,\\\"categories\\\":[%s],\\\"keywords\\\":[%s]}\", " +
            "    jesc(id_cur), jesc(nm), jesc(gn), jesc(cm), jesc(icon_cur), jesc(wm_cur), jesc(exec_cur), (term_cur == \"true\" ? \"true\" : \"false\"), outc, outk); " +
            "} " +
            "END { printf \"{\\\"entries\\\":[ \"; for (i = 1; i <= ecount; i++) printf \"%s%s\", (i > 1 ? \",\" : \"\"), entries[i]; printf \"]}\\n\" }'"
        ]
        stdout: SplitParser {
            id: iconResolverParser
            splitMarker: ""
            property string buf: ""
            onRead: data => { buf += data; }
        }
        onExited: {
            const line = (iconResolverParser.buf || "").trim();
            iconResolverParser.buf = "";
            if (!line) return;
            if (line === svc._lastDesktopAppsScanJson && svc.cachedDesktopAppsRaw && svc.cachedDesktopAppsRaw.length > 0) {
                return;
            }
            try {
                const parsed = JSON.parse(line);
                if (parsed && Array.isArray(parsed.entries) && parsed.entries.length > 0) {
                    svc._lastDesktopAppsScanJson = line;
                    svc.cachedDesktopAppsRaw = parsed.entries;
                    svc._iconPathMemo = ({});
                }
            } catch (e) {}
        }
    }

    function _tryNativeIconPath(candidate) {
        const c = String(candidate || "").trim();
        if (!c) return "";
        if (c.indexOf("file://") === 0 || c.indexOf("image://") === 0) return c;
        if (c.indexOf("/") === 0) return "file://" + c;
        const p = Quickshell.iconPath(c, true);
        return (p && p.length > 0) ? p : "";
    }

    function resolveAppIcon(rawId) {
        const clean = (rawId || "").trim();
        if (!clean) return "";
        if (clean.indexOf("file://") === 0 || clean.indexOf("image://") === 0) return clean;
        if (clean.indexOf("/") === 0) return "file://" + clean;
        if (_iconPathMemo && _iconPathMemo[clean] !== undefined) {
            return _iconPathMemo[clean];
        }

        const lower = clean.toLowerCase();
        const normLower = lower.replace(/[\s_]+/g, "-");
        const map = iconLookupMap || {};
        let resolved = map[clean] || map[lower] || map[normLower] || "";
        if (!resolved && clean.indexOf(".") !== -1) {
            const tail = clean.split(".").pop().toLowerCase();
            if (map[tail]) resolved = map[tail];
        }

        if (!resolved) resolved = _tryNativeIconPath(clean);
        if (!resolved && lower !== clean) resolved = _tryNativeIconPath(lower);
        if (!resolved && normLower !== lower) resolved = _tryNativeIconPath(normLower);

        if (!resolved) {
            const hints = desktopIconHints || {};
            const hintedIcon = hints[clean] || hints[lower] || hints[normLower] || "";
            if (hintedIcon) {
                resolved = map[hintedIcon] || map[hintedIcon.toLowerCase()] || _tryNativeIconPath(hintedIcon);
            }
        }

        if (!resolved && clean.indexOf(".") !== -1) {
            const tailRaw = clean.split(".").pop();
            resolved = _tryNativeIconPath(tailRaw) || _tryNativeIconPath(tailRaw.toLowerCase());
        }

        if (!resolved && (lower === "antigravity-ide" || lower === "antigravity ide")) {
            resolved = _tryNativeIconPath("antigravity") || (map["antigravity"] || "");
        }

        if (!_iconPathMemo || Object.keys(_iconPathMemo).length > 512) {
            _iconPathMemo = ({});
        }
        _iconPathMemo[clean] = resolved || "";
        return resolved || "";
    }

    function classifyDesktopCategory(cats, execStr, iconStr) {
        const joined = ((cats || []).join(" ") + " " + (execStr || "") + " " + (iconStr || "")).toLowerCase();
        if (joined.indexOf("game") !== -1 || joined.indexOf("steam_icon_") !== -1 || joined.indexOf("arcade") !== -1) {
            return { group: "Juegos", label: joined.indexOf("steam") !== -1 ? "Juego · Steam" : "Videojuego" };
        }
        if (joined.indexOf("development") !== -1 || joined.indexOf("ide") !== -1 || joined.indexOf("debugger") !== -1 || joined.indexOf("texteditor") !== -1) {
            return { group: "Desarrollo", label: "Desarrollo y código" };
        }
        if (joined.indexOf("network") !== -1 || joined.indexOf("webbrowser") !== -1 || joined.indexOf("instantmessaging") !== -1 || joined.indexOf("chat") !== -1 || joined.indexOf("email") !== -1 || joined.indexOf("remoteaccess") !== -1) {
            return { group: "Internet", label: "Internet y comunicación" };
        }
        if (joined.indexOf("audiovideo") !== -1 || joined.indexOf("audio") !== -1 || joined.indexOf("video") !== -1 || joined.indexOf("player") !== -1 || joined.indexOf("music") !== -1 || joined.indexOf("recorder") !== -1) {
            return { group: "Multimedia", label: "Audio y multimedia" };
        }
        if (joined.indexOf("graphics") !== -1 || joined.indexOf("2dgraphics") !== -1 || joined.indexOf("vectorgraphics") !== -1 || joined.indexOf("rastergraphics") !== -1 || joined.indexOf("photography") !== -1 || joined.indexOf("office") !== -1 || joined.indexOf("wordprocessor") !== -1 || joined.indexOf("spreadsheet") !== -1 || joined.indexOf("presentation") !== -1 || joined.indexOf("publishing") !== -1 || joined.indexOf("viewer") !== -1) {
            return { group: "Diseño", label: joined.indexOf("office") !== -1 ? "Ofimática y documentos" : "Diseño y creatividad" };
        }
        return { group: "Sistema", label: joined.indexOf("settings") !== -1 ? "Ajustes del sistema" : "Sistema y utilidades" };
    }

    // Catálogo de aplicaciones instaladas (.desktop) cargado desde rawDesktopAppCatalog (solo evalúa ventanas activas cuando el Lanzador está abierto)
    readonly property var desktopApps: {
        const list = rawDesktopAppCatalog || [];
        const checkRunning = theme ? (theme.activeOverlay === "launcher") : false;
        const _seq = (checkRunning && theme) ? theme._rawWindowStateSeq : 0;
        const _openW = (checkRunning && theme) ? (theme.waylandToplevels || []) : [];
        const _openH = (checkRunning && theme) ? (theme.hyprToplevels || []) : [];
        const seen = {};
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            if (!e || e.noDisplay) continue;
            const name = (e.name || "").trim();
            if (!name) continue;
            const dedupKey = name.toLowerCase();
            if (seen[dedupKey]) continue;
            seen[dedupKey] = true;

            const gen = (e.genericName || "").trim();
            const com = (e.comment || "").trim();
            const cats = e.categories || [];
            const kws = e.keywords || [];
            const catInfo = classifyDesktopCategory(cats, e.execString || "", e.icon || "");
            const subtitle = gen.length > 0 ? gen : (com.length > 0 ? com : catInfo.label);
            const iconSrc = resolveAppIcon(e.icon || "") || resolveAppIcon(e.startupClass || "") || resolveAppIcon(e.id || "") || resolveAppIcon(name);
            const blob = [name, gen, com, catInfo.group, catInfo.label, e.id || "", e.startupClass || "", e.execString || "", kws.join(" "), cats.join(" ")].join(" ").toLowerCase();

            const rawExec = cleanDesktopExec(e.execString || "");
            const execClean = (e.runInTerminal && rawExec.length > 0)
                ? ("kitty -e " + rawExec)
                : (rawExec.length > 0 ? rawExec : (e.id || name));

            const running = (checkRunning && theme && (_openH.length > 0 || _openW.length > 0))
                ? theme.hasMatchingRunningToplevel(e.id || "", execClean, e.startupClass || "", name)
                : false;

            out.push({
                id: e.id || name,
                title: name,
                subtitle: subtitle,
                categoryGroup: catInfo.group,
                categoryLabel: catInfo.label,
                iconSource: iconSrc,
                monogram: name.slice(0, 2).toUpperCase(),
                searchBlob: blob,
                nameLower: dedupKey,
                execClean: execClean,
                runInTerminal: !!e.runInTerminal,
                isRunning: running,
                entry: e,
                kind: "desktop"
            });
        }
        out.sort(function(a, b) {
            if (a.isRunning !== b.isRunning) return a.isRunning ? -1 : 1;
            return a.title.localeCompare(b.title, "es", { sensitivity: "base" });
        });
        return out;
    }

    function launchDesktopEntry(entry, forceNew) {
        if (!entry) return;
        if (theme) theme.activeOverlay = "none";
        const isForceNew = Boolean(forceNew);
        const rawExec = cleanDesktopExec(entry.execString || "");
        const fullExec = (entry.runInTerminal && rawExec.length > 0)
            ? ("kitty -e " + rawExec)
            : rawExec;

        if (!isForceNew && theme) {
            const match = theme.findMatchingToplevel(entry.id || "", fullExec, entry.startupClass || "", entry.name || "");
            if (match) {
                if (match.hyprToplevel && match.hyprToplevel.workspace && match.hyprToplevel.workspace.id > 0 && theme.rawSpecialWsName.length > 0) {
                    theme.rawSpecialWsName = "";
                }
                const focusTok = match.appKey || entry.startupClass || entry.id || extractCmdToken(fullExec);
                theme.focusHyprWindow(focusTok, match.address || "");
                return;
            }
        }

        if (entry.runInTerminal) {
            const termParts = tokenizeCommandArgs(defaultTerminalCmd || "kitty");
            const term = termParts.length > 0 ? termParts[0] : "kitty";
            const execArgs = tokenizeCommandArgs(rawExec);
            if (execArgs.length > 0) {
                Quickshell.execDetached([term, "-e"].concat(execArgs));
                return;
            }
        }

        if (rawExec.length > 0) {
            const tok = extractCmdToken(rawExec);
            const extraArg = (isForceNew && (tok === "antigravity-ide" || tok === "antigravity" || tok === "code"))
                ? "--new-window"
                : "";
            executeAppCommand(rawExec, extraArg);
        }
    }

    // Estado de sesión del Lanzador WWDC25 (persistido en `~/.local/state/nimbo/session.json`, fuera de `nimbo.conf`)
    property string pinnedAppsStr: "firefox|kitty|thunar|vlc"
    property string launcherViewMode: "cards" // "cards" | "icons"
    property bool launcherShowInspector: true

    // Propiedades transitorias de solicitud IPC (`quickshell ipc -c nimbo call nimbo setLauncherState ...`)
    property string launcherRequestedViewMode: ""
    property string launcherRequestedCategory: ""
    property string launcherRequestedQuery: ""
    property int launcherRequestEpoch: 0

    onPinnedAppsStrChanged: { if (theme) theme.scheduleSaveSessionState(); }
    onLauncherViewModeChanged: { if (theme) theme.scheduleSaveSessionState(); }
    onLauncherShowInspectorChanged: { if (theme) theme.scheduleSaveSessionState(); }

    readonly property var pinnedAppIds: {
        const raw = (pinnedAppsStr || "").split(/[|,]/);
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const id = (raw[i] || "").trim().toLowerCase();
            if (id.length > 0 && out.indexOf(id) === -1) {
                out.push(id);
            }
        }
        return out;
    }

    function isAppPinned(appId) {
        const k = String(appId || "").trim().toLowerCase();
        if (!k) return false;
        const list = pinnedAppIds || [];
        return list.indexOf(k) !== -1;
    }

    function togglePinApp(appId) {
        const k = String(appId || "").trim().toLowerCase().replace(/[|,]/g, "");
        if (!k) return false;
        const cur = (pinnedAppIds || []).slice();
        const idx = cur.indexOf(k);
        let nowPinned = false;
        if (idx >= 0) {
            cur.splice(idx, 1);
            nowPinned = false;
        } else {
            cur.unshift(k);
            nowPinned = true;
        }
        pinnedAppsStr = cur.slice(0, 32).join("|");
        return nowPinned;
    }

    readonly property var backgroundToplevels: {
        const list = theme ? (theme.waylandToplevels || []) : [];
        const sniList = sysTrayItems || [];
        const slots = ["archivos", "terminal", "navegador", "codigo", "musica"];
        const seen = {};
        const out = [];

        for (let i = 0; i < list.length; i++) {
            const tl = list[i];
            if (!tl) continue;

            let inDock = false;
            if (theme) {
                for (let s = 0; s < slots.length; s++) {
                    if (theme.matchesSlot(tl, slots[s])) {
                        inDock = true;
                        break;
                    }
                }
            }
            if (inDock) continue;

            const rawId = (tl.appId || "").trim();
            const normId = rawId.toLowerCase();
            const tlTitle = (tl.title || "").toLowerCase();
            if (!normId || seen[normId]) continue;

            let inSni = false;
            for (let j = 0; j < sniList.length; j++) {
                const sni = sniList[j];
                if (!sni) continue;
                const sniBlob = [sni.id || "", sni.title || "", sni.tooltipTitle || "", sni.icon || ""].join(" ").toLowerCase();
                if (sniBlob.indexOf(normId) !== -1) {
                    inSni = true;
                    break;
                }
                if ((normId === "vesktop" || tlTitle.indexOf("discord") !== -1) &&
                    (sniBlob.indexOf("discord") !== -1 || sniBlob.indexOf("vesktop") !== -1 || sniBlob.indexOf("chrome_status_icon") !== -1)) {
                    inSni = true;
                    break;
                }
            }
            if (inSni) continue;

            seen[normId] = true;
            const shortName = rawId.indexOf(".") !== -1 ? rawId.split(".").pop() : rawId;
            out.push({
                appId: rawId,
                normId: normId,
                title: tl.title || shortName,
                monogram: shortName.slice(0, 2).toUpperCase(),
                iconSource: resolveAppIcon(rawId),
                toplevel: tl
            });
        }
        return out;
    }

    readonly property bool hasBackgroundApps: (sysTrayItems && sysTrayItems.length > 0) || (backgroundToplevels && backgroundToplevels.length > 0)

    // Estado del menú contextual de aplicaciones en segundo plano (sub_tray_menu)
    property var trayMenuSniItem: null
    property var trayMenuCurrentHandle: null
    property var trayMenuParentHandles: []
    property var trayMenuToplevel: null
    property string trayMenuAppId: ""
    property string trayMenuTitle: ""
    property string trayMenuIcon: ""
    property int trayMenuAnchorRight: 220

    function resolveMatchingBackgroundToplevel(sniItem, fallbackAppId) {
        const list = theme ? (theme.waylandToplevels || []) : [];
        let candidate = (fallbackAppId || "").toLowerCase();
        if (!candidate && sniItem) {
            const sniBlob = [sniItem.id || "", sniItem.title || "", sniItem.tooltipTitle || ""].join(" ").toLowerCase();
            if (sniBlob.indexOf("vesktop") !== -1 || sniBlob.indexOf("discord") !== -1 || sniBlob.indexOf("chrome_status_icon") !== -1) {
                candidate = "vesktop";
            } else if (sniItem.id) {
                candidate = sniItem.id.toLowerCase();
            }
        }
        if (isSteamIdentifier(candidate) || (sniItem && (isSteamIdentifier(sniItem.id) || isSteamIdentifier(sniItem.title) || isSteamIdentifier(sniItem.tooltipTitle)))) {
            const steamMatch = theme ? theme.findMatchingToplevel("steam", "/usr/bin/steam", "steam", "Steam") : null;
            return steamMatch ? steamMatch.waylandToplevel : null;
        }
        if (!candidate) return null;
        for (let i = 0; i < list.length; i++) {
            const tl = list[i];
            if (!tl) continue;
            const aId = (tl.appId || "").toLowerCase();
            const tStr = (tl.title || "").toLowerCase();
            if (aId === candidate || aId.indexOf(candidate) !== -1 || (candidate === "vesktop" && tStr.indexOf("discord") !== -1)) {
                return tl;
            }
        }
        return null;
    }

    function openBackgroundAppMenu(sniItem, toplevelObj, appIdStr, titleStr, iconStr, rightMarginPx) {
        const matchedTl = toplevelObj || resolveMatchingBackgroundToplevel(sniItem, appIdStr);
        const effAppId = (appIdStr || (matchedTl ? matchedTl.appId : "") || (sniItem ? sniItem.id : "") || "").trim();

        // Si ya está abierto el menú de esta misma app, lo cerramos
        if (theme && theme.activeOverlay === "sub_tray_menu" &&
            ((sniItem && trayMenuSniItem === sniItem) || (!sniItem && effAppId.length > 0 && trayMenuAppId === effAppId))) {
            theme.activeOverlay = "none";
            return;
        }

        trayMenuSniItem = sniItem || null;
        trayMenuCurrentHandle = (sniItem && sniItem.hasMenu && sniItem.menu) ? sniItem.menu : null;
        trayMenuParentHandles = [];
        trayMenuToplevel = matchedTl || null;
        trayMenuAppId = effAppId;

        let cleanTitle = (titleStr || "").trim();
        if (!cleanTitle && sniItem) {
            cleanTitle = (sniItem.tooltipTitle || sniItem.title || sniItem.id || "").trim();
            if (cleanTitle.toLowerCase().indexOf("chrome_status_icon") !== -1 && matchedTl && theme) {
                cleanTitle = theme.resolveAppIdToName(matchedTl.appId);
            }
        }
        if (!cleanTitle && effAppId.length > 0 && theme) {
            cleanTitle = theme.resolveAppIdToName(effAppId);
        }
        trayMenuTitle = cleanTitle || "Aplicación en segundo plano";
        trayMenuIcon = iconStr || (sniItem && sniItem.icon ? sniItem.icon : "") || (theme ? theme.resolveAppIdToIcon(effAppId) : "");
        trayMenuAnchorRight = Math.max(20, Math.round(rightMarginPx || 220));
        if (theme) theme.activeOverlay = "sub_tray_menu";
    }

    function pushTraySubMenu(subEntry) {
        if (!subEntry) return;
        const nextStack = (trayMenuParentHandles || []).slice();
        if (trayMenuCurrentHandle) nextStack.push(trayMenuCurrentHandle);
        trayMenuParentHandles = nextStack;
        trayMenuCurrentHandle = subEntry;
    }

    function popTraySubMenu() {
        const stack = (trayMenuParentHandles || []).slice();
        if (stack.length === 0) return;
        const prev = stack.pop();
        trayMenuParentHandles = stack;
        trayMenuCurrentHandle = prev;
    }

    function moveBackgroundToplevelToSpecial(specName) {
        const tl = trayMenuToplevel;
        const rawCls = (trayMenuAppId || (tl ? tl.appId : "") || "").trim().toLowerCase().replace(/[^a-z0-9._ -]/g, "");
        const normCls = rawCls.replace(/[\s_]+/g, "-");
        const safeRaw = escapeLuaString(rawCls);
        const safeNorm = escapeLuaString(normCls);
        const target = "special:" + ((specName || "special").replace(/[^a-zA-Z0-9_-]/g, ""));
        if (theme) theme.activeOverlay = "none";
        if (normCls.length > 0) {
            Quickshell.execDetached([
                "hyprctl", "eval",
                "for _, w in ipairs(hl.get_windows() or {}) do " +
                "  local c = tostring(w.class or ''):lower() " +
                "  local ic = tostring(w.initial_class or ''):lower() " +
                "  local cn = c:gsub('[_%s]+', '-') " +
                "  local icn = ic:gsub('[_%s]+', '-') " +
                "  local exact = (c ~= '' and c == '" + safeRaw + "') or (ic ~= '' and ic == '" + safeRaw + "') or (cn ~= '' and cn == '" + safeNorm + "') or (icn ~= '' and icn == '" + safeNorm + "') " +
                "  local not_ag_mismatch = not (('" + safeNorm + "' == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or ('" + safeNorm + "' == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
                "  local sub = (not_ag_mismatch and #'" + safeNorm + "' >= 3 and ((#cn >= 3 and cn:find('" + safeNorm + "', 1, true) ~= nil) or (#icn >= 3 and icn:find('" + safeNorm + "', 1, true) ~= nil))) " +
                "  if exact or sub then " +
                "    hl.dispatch(hl.dsp.window.move({ window = w, workspace = '" + target + "', follow = false })) " +
                "    break " +
                "  end " +
                "end"
            ]);
        }
    }

    function closeBackgroundToplevel() {
        const tl = trayMenuToplevel;
        const sni = trayMenuSniItem;
        const rawCls = (trayMenuAppId || (tl ? tl.appId : "") || "").trim().toLowerCase().replace(/[^a-z0-9._ -]/g, "");
        const normCls = rawCls.replace(/[\s_]+/g, "-");
        const safeRaw = escapeLuaString(rawCls);
        const safeNorm = escapeLuaString(normCls);
        const isSteamTarget = isSteamIdentifier(trayMenuAppId) ||
            (tl && isSteamIdentifier(tl.appId)) ||
            (sni && (isSteamIdentifier(sni.id) || isSteamIdentifier(sni.title) || isSteamIdentifier(sni.tooltipTitle)));
        if (theme) theme.activeOverlay = "none";
        if (isSteamTarget) {
            shutdownSteamCleanly();
            return;
        }
        if (tl && typeof tl.close === "function") {
            tl.close();
            return;
        }
        if (normCls.length > 0) {
            Quickshell.execDetached([
                "hyprctl", "eval",
                "for _, w in ipairs(hl.get_windows() or {}) do " +
                "  local c = tostring(w.class or ''):lower() " +
                "  local ic = tostring(w.initial_class or ''):lower() " +
                "  local cn = c:gsub('[_%s]+', '-') " +
                "  local icn = ic:gsub('[_%s]+', '-') " +
                "  local exact = (c ~= '' and c == '" + safeRaw + "') or (ic ~= '' and ic == '" + safeRaw + "') or (cn ~= '' and cn == '" + safeNorm + "') or (icn ~= '' and icn == '" + safeNorm + "') " +
                "  local not_ag_mismatch = not (('" + safeNorm + "' == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or ('" + safeNorm + "' == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
                "  local sub = (not_ag_mismatch and #'" + safeNorm + "' >= 3 and ((#cn >= 3 and cn:find('" + safeNorm + "', 1, true) ~= nil) or (#icn >= 3 and icn:find('" + safeNorm + "', 1, true) ~= nil))) " +
                "  if exact or sub then " +
                "    hl.dispatch(hl.dsp.window.close({ window = w })) " +
                "    break " +
                "  end " +
                "end"
            ]);
        }
    }

    function focusBackgroundToplevel(toplevel, appId) {
        const sni = trayMenuSniItem;
        const isSteamTarget = isSteamIdentifier(appId) ||
            (toplevel && isSteamIdentifier(toplevel.appId)) ||
            (sni && (isSteamIdentifier(sni.id) || isSteamIdentifier(sni.title) || isSteamIdentifier(sni.tooltipTitle)));
        if (theme) theme.activeOverlay = "none";
        if (isSteamTarget) {
            const steamMatch = theme ? theme.findMatchingToplevel("steam", "/usr/bin/steam", "steam", "Steam") : null;
            if (steamMatch && theme) {
                theme.focusHyprWindow(steamMatch.appKey || "steam", steamMatch.address || "");
            } else {
                executeAppCommand("/usr/bin/steam", "");
            }
            return;
        }
        let matchedAddr = "";
        if (toplevel) {
            try { toplevel.activate(); } catch (e) {}
            const hList = theme ? (theme.hyprToplevels || []) : [];
            for (let h = 0; h < hList.length; h++) {
                const ht = hList[h];
                if (ht && ht.wayland && ht.wayland === toplevel && ht.address) {
                    matchedAddr = String(ht.address);
                    break;
                }
            }
        }
        const cls = (appId || (toplevel ? toplevel.appId : "") || "").trim();
        if (theme) theme.focusHyprWindow(cls, matchedAddr);
    }
}
