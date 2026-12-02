import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 8C. MOTOR DE PORTAPAPELES (CLIPHIST) Y SELECTOR DE EMOJIS / SÍMBOLOS
    //     Sincronizado declarativamente con `clipboard { ... }` en `nimbo.conf`
    // =========================================================================
    property string pickerTab: "all" // "all" | "text" | "url" | "code" | "color" | "images" | "pinned" | "emoji"
    property string clipboardViewMode: "cards" // "cards" (Bento 2 col) | "grid" (Mosaico)
    property bool clipboardShowInspector: true
    property int clipboardMaxItems: 60
    property string pinnedClipboardStr: ""
    property string recentEmojisStr: "🔥,✨,❤️,👍,🚀,✅,⚡,🎯"

    onClipboardViewModeChanged: { if (theme) theme.scheduleSaveConfig(); }
    onClipboardShowInspectorChanged: { if (theme) theme.scheduleSaveConfig(); }
    onClipboardMaxItemsChanged: { if (theme) theme.scheduleSaveConfig(); }
    onPinnedClipboardStrChanged: { if (theme) theme.scheduleSaveSessionState(); }
    onRecentEmojisStrChanged: { if (theme) theme.scheduleSaveSessionState(); }

    property var clipboardAllItems: []
    property var clipboardTextItems: []
    property var clipboardImageItems: []
    property int clipboardThumbToken: 0
    property var emojiCatalog: []
    property bool emojiCatalogLoaded: false
    readonly property string emojisCatalogPath: (theme ? theme.homeDir : "") + "/.config/nimbo/emojis.txt"

    readonly property var recentEmojiList: {
        const raw = (recentEmojisStr || "🔥,✨,❤️,👍,🚀,✅,⚡,🎯").split(",");
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const ch = (raw[i] || "").trim();
            if (ch.length > 0 && out.indexOf(ch) === -1) {
                out.push(ch);
            }
        }
        return out.slice(0, 8);
    }

    function normalizePinKey(preview) {
        return encodeURIComponent(String(preview || "").trim().slice(0, 140)).replace(/\|/g, "%7C");
    }

    function isPreviewPinned(preview) {
        const k = normalizePinKey(preview);
        if (!k) return false;
        const parts = (pinnedClipboardStr || "").split("|").filter(Boolean);
        return parts.indexOf(k) !== -1;
    }

    function hexToRgbLabel(hexStr) {
        const clean = String(hexStr || "").trim().replace(/^#/, "");
        if (clean.length === 6) {
            const r = parseInt(clean.substring(0, 2), 16);
            const g = parseInt(clean.substring(2, 4), 16);
            const b = parseInt(clean.substring(4, 6), 16);
            if (!isNaN(r) && !isNaN(g) && !isNaN(b)) {
                return "RGB(" + r + ", " + g + ", " + b + ")";
            }
        }
        return "COLOR HEXADECIMAL";
    }

    property var clipboardLoadProc: Process {
        property string rawOut: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo picker clipboard --limit \"$1\" --json",
            "--",
            String(svc.clipboardMaxItems || 60)
        ]
        running: false
        onStarted: { rawOut = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { svc.clipboardLoadProc.rawOut += data; }
        }
        onExited: code => {
            const payload = (svc.clipboardLoadProc.rawOut || "").trim();
            svc.clipboardLoadProc.rawOut = "";
            if (code !== 0 || !payload) return;

            let parsedList = [];
            try {
                const parsed = JSON.parse(payload);
                if (Array.isArray(parsed)) {
                    parsedList = parsed;
                } else if (parsed && Array.isArray(parsed.items)) {
                    parsedList = parsed.items;
                }
            } catch (e) {
                parsedList = [];
            }

            const all = [];
            const txt = [];
            const img = [];
            const browserName = (svc.theme ? svc.theme.getDefaultLabel("navegador") : "") || "Navegador";
            const codeName = (svc.theme ? svc.theme.getDefaultLabel("codigo") : "") || "Editor";

            for (let i = 0; i < parsedList.length; i++) {
                const rawIt = parsedList[i];
                if (!rawIt || !rawIt.id) continue;
                const id = String(rawIt.id);
                const numId = (typeof rawIt.numId === "number" && !isNaN(rawIt.numId))
                    ? rawIt.numId
                    : (parseInt(id, 10) || (parsedList.length - i));
                const preview = String(rawIt.preview || "");
                const textVal = String(rawIt.text !== undefined ? rawIt.text : (rawIt.fullText || preview));
                const fullText = String(rawIt.fullText !== undefined ? rawIt.fullText : textVal);
                const rawLine = String(rawIt.raw || (id + "\t" + preview));
                const isImg = Boolean(rawIt.isImage || rawIt.kind === "image");
                const cleanSingle = preview.replace(/\s+/g, " ").trim();
                const isUrl = !isImg && Boolean(rawIt.isUrl || rawIt.kind === "url" || /^https?:\/\/\S+/i.test(cleanSingle));
                const isColor = !isImg && Boolean(rawIt.isColor || rawIt.kind === "color" || /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(cleanSingle));
                const isCode = !isImg && !isUrl && !isColor && Boolean(
                    rawIt.isCode || rawIt.kind === "code" ||
                    fullText.indexOf("\n") !== -1 ||
                    preview.indexOf("{") !== -1 ||
                    preview.indexOf(";") !== -1 ||
                    preview.indexOf("fn ") !== -1 ||
                    preview.indexOf("function ") !== -1 ||
                    preview.indexOf("const ") !== -1 ||
                    preview.indexOf("import ") !== -1 ||
                    preview.indexOf("sudo ") !== -1 ||
                    preview.indexOf("git ") !== -1
                );

                const pinned = Boolean(rawIt.isPinned || rawIt.pinned || svc.isPreviewPinned(preview));
                const imgPath = String(rawIt.imagePath || rawIt.thumbPath || "");
                const lineArr = fullText.split(/\r?\n/);
                const lineCount = lineArr.length;
                const charCount = fullText.length;

                let titleText = cleanSingle;
                let subText = "";
                let kindGroup = "Texto";
                let kindTag = "TEXTO";
                let iconName = "file-text";

                if (isImg) {
                    const imgClean = preview
                        .replace(/^\[\[\s*binary data\s*/i, "")
                        .replace(/\s*\]\]$/, "")
                        .trim();
                    titleText = "Imagen · #" + id;
                    subText = imgClean.length > 0 ? imgClean.toUpperCase() : "CAPTURA PNG";
                    kindGroup = "Imágenes";
                    kindTag = "IMAGEN · " + subText;
                    iconName = "image";
                } else if (isColor) {
                    titleText = cleanSingle.toUpperCase();
                    subText = svc.hexToRgbLabel(cleanSingle);
                    kindGroup = "Colores";
                    kindTag = "COLOR HEX · " + subText;
                    iconName = "palette";
                } else if (isUrl) {
                    const hostMatch = cleanSingle.match(/^https?:\/\/([^\/]+)/i);
                    const host = hostMatch ? hostMatch[1] : cleanSingle;
                    titleText = cleanSingle;
                    subText = host + " · Abrir con " + browserName;
                    kindGroup = "Enlaces";
                    kindTag = "ENLACE WEB · " + browserName.toUpperCase();
                    iconName = "link";
                } else if (isCode) {
                    const firstLine = (lineArr[0] || cleanSingle).trim();
                    const secondLine = lineArr.length > 1 ? (lineArr[1] || "").trim() : "";
                    titleText = firstLine.length > 0 ? firstLine : cleanSingle;
                    subText = secondLine.length > 0 ? secondLine : (charCount + " caracteres · " + codeName);
                    kindGroup = "Código";
                    kindTag = "CÓDIGO · " + lineCount + (lineCount === 1 ? " LÍNEA" : " LÍNEAS");
                    iconName = "codigo";
                } else {
                    const firstLine = (lineArr[0] || cleanSingle).trim();
                    const secondLine = lineArr.length > 1 ? (lineArr[1] || "").trim() : "";
                    titleText = firstLine.length > 0 ? firstLine : cleanSingle;
                    subText = secondLine.length > 0 ? secondLine : (charCount + " caracteres en portapapeles");
                    kindGroup = "Texto";
                    kindTag = "TEXTO · " + charCount + " CAR.";
                    iconName = "file-text";
                }

                const entry = {
                    id: id,
                    numId: numId,
                    addedOrder: parsedList.length - i,
                    recentRank: i + 1,
                    raw: rawLine,
                    text: textVal,
                    preview: preview,
                    fullText: fullText,
                    kind: String(rawIt.kind || (isImg ? "image" : (isColor ? "color" : (isUrl ? "url" : (isCode ? "code" : "text"))))),
                    title: titleText,
                    subtitle: subText,
                    kindGroup: kindGroup,
                    kindTag: (pinned ? "FIJADO · " : "") + kindTag,
                    icon: iconName,
                    isImage: isImg,
                    isUrl: isUrl,
                    isColor: isColor,
                    isCode: isCode,
                    pinned: pinned,
                    isPinned: pinned,
                    lineCount: lineCount,
                    charCount: charCount,
                    thumbPath: imgPath,
                    imagePath: imgPath
                };

                all.push(entry);
                if (isImg) img.push(entry);
                else txt.push(entry);
            }

            // Mantener estrictamente el orden de añadido de cliphist (por ID numérico) sin alterar la secuencia por fijados
            all.sort((a, b) => b.numId - a.numId);
            txt.sort((a, b) => b.numId - a.numId);
            img.sort((a, b) => b.numId - a.numId);
            for (let k = 0; k < all.length; k++) {
                all[k].recentRank = k + 1;
                all[k].addedOrder = all.length - k;
            }

            svc.clipboardThumbToken = svc.clipboardThumbToken + 1;
            svc.clipboardAllItems = all;
            svc.clipboardTextItems = txt;
            svc.clipboardImageItems = img;
        }
    }
    readonly property var clipboardFetchProc: clipboardLoadProc

    property string emojiQueryPending: ""
    property string emojiQueryResolvedFor: ""
    property var emojiQueryResults: []

    property var emojiLoadProc: Process {
        property string rawOut: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo picker emojis --limit 4000 --json"
        ]
        running: false
        onStarted: { rawOut = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { svc.emojiLoadProc.rawOut += data; }
        }
        onExited: code => {
            const payload = (svc.emojiLoadProc.rawOut || "").trim();
            svc.emojiLoadProc.rawOut = "";
            if (code !== 0 || !payload) return;
            try {
                const parsed = JSON.parse(payload);
                const rawItems = (parsed && Array.isArray(parsed.items)) ? parsed.items : [];
                const catalog = [];
                for (let i = 0; i < rawItems.length; i++) {
                    const it = rawItems[i];
                    if (!it || !it.char) continue;
                    const ch = String(it.char);
                    const nm = String(it.name || ch);
                    const cp = String(it.codepoint || "UTF-8");
                    catalog.push({
                        char: ch,
                        name: nm,
                        codepoint: cp,
                        recent: Boolean(it.recent),
                        isPinned: Boolean(it.isPinned || it.recent),
                        search: (ch + " " + nm).toLowerCase()
                    });
                }
                svc.emojiCatalog = catalog;
                svc.emojiCatalogLoaded = true;
            } catch (e) {}
        }
    }

    property var emojiQueryProc: Process {
        property string rawOut: ""
        running: false
        onStarted: { rawOut = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { svc.emojiQueryProc.rawOut += data; }
        }
        onExited: code => {
            const payload = (svc.emojiQueryProc.rawOut || "").trim();
            svc.emojiQueryProc.rawOut = "";
            const resolvedQ = svc.emojiQueryPending;
            if (code !== 0 || !payload) return;
            try {
                const parsed = JSON.parse(payload);
                const rawItems = (parsed && Array.isArray(parsed.items)) ? parsed.items : [];
                const out = [];
                for (let i = 0; i < rawItems.length; i++) {
                    const it = rawItems[i];
                    if (!it || !it.char) continue;
                    const ch = String(it.char);
                    const nm = String(it.name || ch);
                    out.push({
                        char: ch,
                        name: nm,
                        codepoint: String(it.codepoint || "UTF-8"),
                        recent: Boolean(it.recent),
                        isPinned: Boolean(it.isPinned || it.recent),
                        search: (ch + " " + nm).toLowerCase()
                    });
                }
                svc.emojiQueryResults = out;
                svc.emojiQueryResolvedFor = resolvedQ;
            } catch (e) {}
        }
    }

    function requestEmojiQuery(rawQuery, maxCount) {
        const q = String(rawQuery || "").trim().toLowerCase();
        if (!q) {
            emojiQueryPending = "";
            emojiQueryResolvedFor = "";
            emojiQueryResults = [];
            return;
        }
        if (emojiQueryResolvedFor === q && emojiQueryResults.length > 0) return;
        emojiQueryPending = q;
        emojiQueryProc.running = false;
        emojiQueryProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo picker emojis \"$1\" --limit \"$2\" --json",
            "--",
            q,
            String(maxCount || 168)
        ];
        emojiQueryProc.running = true;
    }

    function refreshClipboardHistory() {
        if (!clipboardLoadProc.running) {
            clipboardLoadProc.command = [
                "sh", "-c",
                "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo picker clipboard --limit \"$1\" --json",
                "--",
                String(clipboardMaxItems || 60)
            ];
            clipboardLoadProc.running = true;
        }
        if (!emojiCatalogLoaded && !emojiLoadProc.running) {
            emojiLoadProc.running = true;
        }
    }

    function openPicker(tab) {
        let norm = "all";
        if (tab === "emoji" || tab === "emojis") norm = "emoji";
        else if (tab === "image" || tab === "images" || tab === "img") norm = "images";
        else if (tab === "text" || tab === "clipboard") norm = "all";
        else if (tab) norm = tab;

        if (theme && theme.activeOverlay === "picker" && pickerTab === norm) {
            theme.activeOverlay = "none";
            return;
        }
        pickerTab = norm;
        refreshClipboardHistory();
        if (theme) theme.activeOverlay = "picker";
    }

    function toggleClipboard() {
        openPicker("all");
    }

    function toggleEmojis() {
        openPicker("emoji");
    }

    function copyClipboardItem(item) {
        if (!item || !item.raw) return;
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s' \"$1\" | cliphist decode | wl-copy",
            "--",
            item.raw
        ]);
    }

    property string _deferredFocusSlot: ""
    property string _deferredFocusCmd: ""

    property var deferredAppFocusTimer: Timer {
        interval: 150
        repeat: false
        onTriggered: svc.focusRunningApp(svc._deferredFocusSlot, svc._deferredFocusCmd)
    }

    function focusRunningApp(slotId, fallbackCmd) {
        if (!theme) return false;
        const sId = String(slotId || "").trim();
        const cmd = theme.normalizeAppCommand(fallbackCmd || (sId ? theme.getDefaultCommand(sId) : ""));
        const tok = theme.extractCmdToken(cmd);

        if (cmd.length > 0 && tok !== "xdg-open") {
            const match = theme.findMatchingToplevel("", cmd, tok, "");
            if (match) {
                theme.focusHyprWindow(match.appKey || tok, match.address || "");
                return true;
            }
        }

        if (sId.length > 0) {
            const hList = theme.hyprToplevels || [];
            for (let h = 0; h < hList.length; h++) {
                const ht = hList[h];
                if (!ht || (ht.lastIpcObject && ht.lastIpcObject.mapped === false)) continue;
                const k = theme.toplevelAppKey(ht);
                const probe = { appId: k, title: (ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || "") };
                if (theme.matchesConfiguredSlot(probe, sId) || theme.matchesSlot(probe, sId)) {
                    theme.focusHyprWindow(k || tok, String(ht.address || ""));
                    return true;
                }
            }
            const wList = theme.waylandToplevels || [];
            for (let i = 0; i < wList.length; i++) {
                const tl = wList[i];
                if (tl && (theme.matchesConfiguredSlot(tl, sId) || theme.matchesSlot(tl, sId))) {
                    theme.focusHyprWindow(tl.appId || tok, "");
                    return true;
                }
            }
        }

        if (tok && tok !== "xdg-open") {
            theme.focusHyprWindow(tok, "");
            return true;
        }
        return false;
    }

    function scheduleFocusRunningApp(slotId, fallbackCmd) {
        _deferredFocusSlot = String(slotId || "");
        _deferredFocusCmd = String(fallbackCmd || "");
        deferredAppFocusTimer.restart();
    }

    function openClipboardUrl(urlStr) {
        const clean = String(urlStr || "").replace(/[\0\r\n]/g, "").trim();
        if (!/^https?:\/\/\S+$/i.test(clean)) return;
        if (theme) theme.activeOverlay = "none";
        Quickshell.execDetached([
            "sh", "-c",
            "nohup xdg-open -- \"$1\" </dev/null >/dev/null 2>&1 &",
            "sh",
            clean
        ]);
        scheduleFocusRunningApp("navegador", (theme ? theme.defaultBrowserCmd : "") || "firefox");
    }

    function openClipboardInEditor(item) {
        if (!item || !item.raw) return;
        const editorCmd = (theme ? theme.defaultCodeCmd : "") || "kitty -e vim";
        const editorArgs = theme ? theme.tokenizeCommandArgs(editorCmd) : editorCmd.split(/\s+/);
        if (editorArgs.length === 0) return;
        if (theme) theme.activeOverlay = "none";
        Quickshell.execDetached([
            "sh", "-c",
            "umask 077 && RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\" && " +
            "OUT=\"$RDIR/nimbo_clip_snippet.txt\" && " +
            "RAW=\"$1\"; shift; " +
            "printf '%s' \"$RAW\" | cliphist decode > \"$OUT\" 2>/dev/null && " +
            "nohup \"$@\" \"$OUT\" </dev/null >/dev/null 2>&1 &",
            "sh",
            item.raw
        ].concat(editorArgs));
        scheduleFocusRunningApp("codigo", editorCmd);
    }

    function togglePinClipboardItem(item) {
        if (!item || !item.preview) return;
        const k = normalizePinKey(item.preview);
        if (!k) return;
        const cur = (pinnedClipboardStr || "").split("|").filter(Boolean);
        const idx = cur.indexOf(k);
        if (idx >= 0) cur.splice(idx, 1);
        else cur.unshift(k);
        pinnedClipboardStr = cur.slice(0, 24).join("|");
        refreshClipboardHistory();
    }

    function deleteClipboardItem(item) {
        if (!item || !item.raw) return;
        const targetId = String(item.id || "").replace(/[^a-zA-Z0-9._-]/g, "");
        clipboardAllItems = (clipboardAllItems || []).filter(i => i.id !== item.id);
        clipboardTextItems = (clipboardTextItems || []).filter(i => i.id !== item.id);
        clipboardImageItems = (clipboardImageItems || []).filter(i => i.id !== item.id);
        Quickshell.execDetached([
            "sh", "-c",
            "RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\"; printf '%s' \"$1\" | cliphist delete && [ -n \"$2\" ] && rm -f \"$RDIR/nimbo/clip-thumbs/$2.png\" \"$RDIR/nimbo_clip_thumbs/$2.png\"",
            "sh",
            item.raw,
            targetId
        ]);
    }

    function clearClipboardText() {
        clipboardTextItems = [];
        clipboardAllItems = (clipboardAllItems || []).filter(i => i.isImage);
        Quickshell.execDetached([
            "sh", "-c",
            "cliphist list | awk -F'\\t' '!/\\[\\[ binary data/ { print }' | while IFS= read -r line; do printf '%s\\n' \"$line\" | cliphist delete; done"
        ]);
    }

    function clearClipboardImages() {
        clipboardImageItems = [];
        clipboardAllItems = (clipboardAllItems || []).filter(i => !i.isImage);
        Quickshell.execDetached([
            "sh", "-c",
            "RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\"; cliphist list | awk -F'\\t' '/\\[\\[ binary data/ { print }' | while IFS= read -r line; do printf '%s\\n' \"$line\" | cliphist delete; done && rm -rf \"$RDIR/nimbo/clip-thumbs/\"* \"$RDIR/nimbo_clip_thumbs/\"*"
        ]);
    }

    function clearClipboardAll() {
        clipboardAllItems = [];
        clipboardTextItems = [];
        clipboardImageItems = [];
        Quickshell.execDetached([
            "sh", "-c",
            "RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\"; cliphist wipe && rm -rf \"$RDIR/nimbo/clip-thumbs/\"* \"$RDIR/nimbo_clip_thumbs/\"*"
        ]);
    }

    function copyEmojiChar(emojiChar) {
        if (!emojiChar) return;
        const ch = String(emojiChar).trim();
        if (!ch) return;
        const cur = recentEmojiList.slice();
        const filtered = cur.filter(e => e !== ch);
        filtered.unshift(ch);
        recentEmojisStr = filtered.slice(0, 8).join(",");
        Quickshell.execDetached(["wl-copy", ch]);
    }

    function searchEmojis(query, maxCount) {
        const limit = maxCount || 144;
        const q = (query || "").trim().toLowerCase();
        if (q && emojiQueryResolvedFor === q && emojiQueryResults && emojiQueryResults.length > 0) {
            return emojiQueryResults.slice(0, limit);
        }
        const all = emojiCatalog || [];
        if (all.length === 0) return [];
        if (!q) return all.slice(0, limit);
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const it = all[i];
            if (it.search.indexOf(q) !== -1) {
                out.push(it);
                if (out.length >= limit) break;
            }
        }
        return out;
    }
}
