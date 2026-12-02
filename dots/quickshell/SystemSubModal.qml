import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "panels" as Panels

// =============================================================================
// SUBVENTANAS DE BANDEJA DEL SISTEMA (Wi-Fi, Sonido, Teclado, Batería + Rendimiento rápido)
// Basado en la vista flotante "Rendimiento · Consulta rápida" (436 px) de Nimbo.original.fig
// =============================================================================
PanelWindow {
    id: subWindow

    required property var theme

    readonly property bool isWifi: theme.activeOverlay === "sub_wifi"
    readonly property bool isBluetooth: theme.activeOverlay === "sub_bluetooth"
    readonly property bool isSound: theme.activeOverlay === "sub_sound"
    readonly property bool isKeyboard: theme.activeOverlay === "sub_keyboard"
    readonly property bool isBattery: theme.activeOverlay === "sub_battery"
    readonly property bool isCalendar: theme.activeOverlay === "sub_calendar"
    readonly property bool isClock: theme.activeOverlay === "sub_clock"
    readonly property bool isTrayMenu: theme.activeOverlay === "sub_tray_menu"
    readonly property bool isNotifications: theme.activeOverlay === "sub_notifications"
    readonly property string activeSub: theme.activeOverlay
    readonly property bool isOpen: isWifi || isBluetooth || isSound || isKeyboard || isBattery || isCalendar || isClock || isTrayMenu || isNotifications

    visible: isOpen
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-submodal"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (isOpen && !theme.screenshotStudioOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    function repaintCanvases(item) {
        if (!item || !item.visible) return;
        if (typeof item.requestPaint === "function") {
            item.requestPaint();
        }
        if (item.item) {
            repaintCanvases(item.item);
        }
        const ch = item.children || [];
        for (let i = 0; i < ch.length; i++) {
            repaintCanvases(ch[i]);
        }
    }

    function scheduleFullRepaint() {
        repaintCanvases(subModalCard);
        Qt.callLater(function() {
            repaintCanvases(subModalCard);
        });
    }

    property int staggerEpoch: 0
    onStaggerEpochChanged: if (isOpen && subBgCanvas) subBgCanvas.triggerImpulse("tab", 0.75)

    onIsOpenChanged: {
        if (isOpen) {
            hoveredDockIndex = -1;
            staggerEpoch++;
            if (!calInputEditing && pendingWifiSsid.length === 0) {
                subModalCard.forceActiveFocus();
            }
            cardOpenAnim.restart();
            subNotchMorphAnim.restart();
            scheduleFullRepaint();
        } else {
            hoveredDockIndex = -1;
        }
    }
    onWifiSubTabChanged: {
        staggerEpoch++;
        if (wifiSubLoader.item && wifiSubLoader.item.tabPulseAnim) wifiSubLoader.item.tabPulseAnim.restart();
        scheduleFullRepaint();
    }
    onBtSubTabChanged: {
        staggerEpoch++;
        if (btSubLoader.item && btSubLoader.item.tabPulseAnim) btSubLoader.item.tabPulseAnim.restart();
        scheduleFullRepaint();
    }
    onBtCatFilterChanged: {
        staggerEpoch++;
        if (btSubLoader.item && btSubLoader.item.filterPulseAnim) btSubLoader.item.filterPulseAnim.restart();
        scheduleFullRepaint();
    }
    onSoundSubTabChanged: {
        staggerEpoch++;
        if (soundSubLoader.item && soundSubLoader.item.tabPulseAnim) soundSubLoader.item.tabPulseAnim.restart();
        scheduleFullRepaint();
    }
    onKbSubTabChanged: {
        staggerEpoch++;
        if (kbSubLoader.item && kbSubLoader.item.tabPulseAnim) kbSubLoader.item.tabPulseAnim.restart();
        scheduleFullRepaint();
    }
    onBatSubTabChanged: {
        staggerEpoch++;
        if (batSubLoader.item && batSubLoader.item.tabPulseAnim) batSubLoader.item.tabPulseAnim.restart();
        scheduleFullRepaint();
    }
    onCalSubTabChanged: {
        staggerEpoch++;
        if (calSubLoader.item && calSubLoader.item.tabPulseAnim) calSubLoader.item.tabPulseAnim.restart();
        scheduleFullRepaint();
    }
    onClockSubTabChanged: {
        staggerEpoch++;
        if (clockSubLoader.item && clockSubLoader.item.tabPulseAnim) clockSubLoader.item.tabPulseAnim.restart();
        scheduleFullRepaint();
    }
    onNotifSubTabChanged: {
        staggerEpoch++;
        if (notifSubLoader.item && notifSubLoader.item.tabPulseAnim) notifSubLoader.item.tabPulseAnim.restart();
        scheduleFullRepaint();
    }
    onNotifAppFilterChanged: {
        staggerEpoch++;
        if (notifSubLoader.item && notifSubLoader.item.tabPulseAnim) notifSubLoader.item.tabPulseAnim.restart();
        scheduleFullRepaint();
    }

    anchors {
        left: isNotifications && theme.barPosition !== "right"
        right: !isNotifications || theme.barPosition === "right"
        bottom: !isNotifications ? (theme.barPosition !== "top") : (theme.barPosition === "bottom")
        top: !isNotifications ? (theme.barPosition === "top") : (theme.barPosition !== "bottom")
    }

    margins {
        left: isNotifications ? (theme.barPosition === "left" ? 84 : 24) : 0
        right: isTrayMenu ? theme.trayMenuAnchorRight : (theme.barPosition === "right" ? 84 : 24)
        bottom: theme.barPosition === "bottom" ? 76 : 24
        top: theme.barPosition === "top" ? 76 : 24
    }

    property string wifiSubTab: "redes" // "redes" | "velocidad" | "dns"
    property string btSubTab: "dispositivos" // "dispositivos" | "audio" | "adaptador"
    property string btCatFilter: "todos" // "todos" | "audio" | "entrada" | "otros"
    property string soundSubTab: "salida" // "salida" | "mezclador" | "entrada" | "estudio"
    property string kbSubTab: "layouts" // "layouts" | "cadencia" | "touchpad"
    property string batSubTab: "nucleos" // "nucleos" | "termica" | "procesos"
    property string calSubTab: "almanaque" // "almanaque" | "agenda" | "nuevo"
    property string clockSubTab: "pronostico" // "pronostico" | "atmosfera" | "mundial"
    property string notifSubTab: "todas" // "todas" | "criticas" | "apps" | "config"
    property string notifAppFilter: ""
    property string pendingWifiSsid: ""
    property string inspectedBtMac: ""
    property string inspectedSinkName: ""
    property bool showTypedPassword: false
    property bool calInputEditing: false

    readonly property var filteredBtDevices: {
        const list = subWindow.theme.btDevices || [];
        if (btCatFilter === "todos") return list;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const d = list[i];
            if (!d) continue;
            if (btCatFilter === "audio" && d.icon === "headphones") out.push(d);
            else if (btCatFilter === "entrada" && (d.icon === "gamepad" || d.icon === "keyboard")) out.push(d);
            else if (btCatFilter === "otros" && d.icon !== "headphones" && d.icon !== "gamepad" && d.icon !== "keyboard") out.push(d);
        }
        return out;
    }

    QsMenuOpener {
        id: trayMenuOpener
        menu: subWindow.isTrayMenu ? subWindow.theme.trayMenuCurrentHandle : null
    }

    readonly property var trayMenuEntries: (trayMenuOpener.children && trayMenuOpener.children.values) ? trayMenuOpener.children.values : []

    readonly property int criticalNotificationsCount: {
        const list = subWindow.theme.notificationsList || [];
        let c = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].urgency === "critical") c++;
        }
        return c;
    }

    readonly property var groupedNotificationApps: {
        const list = subWindow.theme.notificationsList || [];
        const groups = {};
        const order = [];
        for (let i = 0; i < list.length; i++) {
            const n = list[i];
            if (!n) continue;
            const app = (n.appName || "Sistema").trim() || "Sistema";
            if (!groups[app]) {
                groups[app] = {
                    appName: app,
                    desktopEntry: n.desktopEntry || "",
                    appIconSource: n.appIconSource || "",
                    count: 0,
                    criticalCount: 0,
                    latestSummary: n.summary || "Notificación",
                    latestBody: n.body || "",
                    latestTimeText: n.timeText || "",
                    latestId: n.id
                };
                order.push(app);
            }
            groups[app].count++;
            if (n.urgency === "critical") groups[app].criticalCount++;
            if (!groups[app].appIconSource && n.appIconSource) {
                groups[app].appIconSource = n.appIconSource;
            }
        }
        const out = [];
        for (let j = 0; j < order.length; j++) {
            out.push(groups[order[j]]);
        }
        return out;
    }

    function dismissNotificationsByApp(appName) {
        const target = (appName || "").trim();
        if (!target) return;
        const list = subWindow.theme.notificationsList || [];
        const ids = [];
        for (let i = 0; i < list.length; i++) {
            const n = list[i];
            if (n && ((n.appName || "Sistema").trim() || "Sistema") === target) {
                ids.push(n.id);
            }
        }
        for (let k = 0; k < ids.length; k++) {
            subWindow.theme.dismissNotification(ids[k]);
        }
        if (subWindow.notifAppFilter === target) {
            subWindow.notifAppFilter = "";
        }
    }

    readonly property var filteredNotifications: {
        const list = subWindow.theme.notificationsList || [];
        const filterApp = (notifAppFilter || "").trim();
        const onlyCrit = (notifSubTab === "criticas");
        if (!onlyCrit && filterApp.length === 0) return list;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const n = list[i];
            if (!n) continue;
            if (onlyCrit && n.urgency !== "critical") continue;
            if (filterApp.length > 0 && ((n.appName || "Sistema").trim() || "Sistema") !== filterApp) continue;
            out.push(n);
        }
        return out;
    }

    readonly property int bubbleOverflow: 36
    readonly property int headerTopOffset: bubbleOverflow + 64
    readonly property real cardWidth: subModalCard.width

    implicitWidth: isTrayMenu ? 388 : 488
    implicitHeight: {
        if (isTrayMenu && trayMenuSubLoader.item) return trayMenuSubLoader.item.implicitHeight + headerTopOffset + 22;
        if (isNotifications && notifSubLoader.item) return notifSubLoader.item.implicitHeight + headerTopOffset + 22;
        if (isClock && clockSubLoader.item) return clockSubLoader.item.implicitHeight + headerTopOffset + 22;
        if (isCalendar && calSubLoader.item) return calSubLoader.item.implicitHeight + headerTopOffset + 22;
        if (isBattery && batSubLoader.item) return batSubLoader.item.implicitHeight + headerTopOffset + 22;
        if (isWifi && wifiSubLoader.item) return wifiSubLoader.item.implicitHeight + headerTopOffset + 22;
        if (isBluetooth && btSubLoader.item) return btSubLoader.item.implicitHeight + headerTopOffset + 22;
        if (isSound && soundSubLoader.item) return soundSubLoader.item.implicitHeight + headerTopOffset + 22;
        if (isKeyboard && kbSubLoader.item) return kbSubLoader.item.implicitHeight + headerTopOffset + 22;
        return 350;
    }

    readonly property var topDockItems: {
        if (isTrayMenu) {
            return [
                { id: "inspector", icon: "apps",         label: subWindow.trayMenuEntries.length > 0 ? ("Menú (" + subWindow.trayMenuEntries.length + ")") : "Proceso", active: true },
                { id: "focus",     icon: "crosshair",    label: "Enfocar",  active: false },
                { id: "super_s",   icon: "panel-bottom", label: "Super+S",  active: false },
                { id: "close",     icon: "close",        label: "Terminar", active: false }
            ];
        }
        if (isNotifications) {
            return [
                { id: "todas",    icon: "bell",                                          label: subWindow.theme.notificationCount > 0 ? ("Bandeja (" + subWindow.theme.notificationCount + ")") : "Bandeja", active: subWindow.notifSubTab === "todas" },
                { id: "criticas", icon: "shield",                                        label: subWindow.criticalNotificationsCount > 0 ? ("Urgentes (" + subWindow.criticalNotificationsCount + ")") : "Urgentes", active: subWindow.notifSubTab === "criticas" || subWindow.criticalNotificationsCount > 0 },
                { id: "apps",     icon: "apps",                                          label: subWindow.groupedNotificationApps.length > 0 ? ("Fuentes (" + subWindow.groupedNotificationApps.length + ")") : "Fuentes", active: subWindow.notifSubTab === "apps" },
                { id: "config",   icon: "sliders-h",                                     label: "Sonido/Pop", active: subWindow.notifSubTab === "config" },
                { id: "dnd",      icon: subWindow.theme.dndActive ? "bell-off" : "moon", label: subWindow.theme.dndActive ? "Silencio" : "Alertas", active: subWindow.theme.dndActive }
            ];
        }
        if (isWifi) {
            return [
                { id: "redes",     icon: "wifi",         label: "Redes",    active: subWindow.wifiSubTab === "redes" },
                { id: "velocidad", icon: "speed",        label: "Tráfico",  active: subWindow.wifiSubTab === "velocidad" },
                { id: "dns",       icon: "globe",        label: "DNS & IP", active: subWindow.wifiSubTab === "dns" },
                { id: "gaming",    icon: "gamepad",      label: "Anti-Lag", active: subWindow.wifiSubTab === "gaming" || subWindow.theme.gamingPingMode },
                { id: "scan",      icon: "refresh",      label: subWindow.theme.wifiScanningNow ? "Buscando" : "Escanear", active: subWindow.theme.wifiShowingScanResults || subWindow.theme.wifiScanningNow },
                { id: "power",     icon: "power",        label: subWindow.theme.wifiEnabled ? "Activo" : "Off",           active: subWindow.theme.wifiEnabled }
            ];
        }
        if (isBluetooth) {
            return [
                { id: "dispositivos", icon: (subWindow.theme.btHeroDevice && subWindow.theme.btHeroDevice.connected) ? "bluetooth-connected" : "bluetooth", label: "Vínculos", active: subWindow.btSubTab === "dispositivos" },
                { id: "audio",        icon: "headphones", label: "Audio Hi-Fi", active: subWindow.btSubTab === "audio" || subWindow.theme.btAudioProfile === "a2dp-sink" },
                { id: "adaptador",    icon: "sliders",    label: "HCI Host",    active: subWindow.btSubTab === "adaptador" || subWindow.theme.btDiscoverable },
                { id: "scan",         icon: "refresh",    label: subWindow.theme.btScanningNow ? "Buscando" : "Escanear", active: subWindow.theme.btShowingScanResults || subWindow.theme.btScanningNow },
                { id: "power",        icon: "power",      label: subWindow.theme.btEnabled ? "Activo" : "Off",            active: subWindow.theme.btEnabled }
            ];
        }
        if (isSound) {
            return [
                { id: "salida",    icon: subWindow.theme.isBluetoothSinkActive ? "headphones" : subWindow.theme.volumeIconName, label: "Salidas",     active: subWindow.soundSubTab === "salida" },
                { id: "mezclador", icon: "musica",                                                                              label: subWindow.theme.audioAppStreams.length > 0 ? ("Apps (" + subWindow.theme.audioAppStreams.length + ")") : "Apps", active: subWindow.soundSubTab === "mezclador" || subWindow.theme.audioAppStreams.length > 0 },
                { id: "entrada",   icon: subWindow.theme.micMuted ? "mic-off" : "mic",                                          label: "Micrófono",   active: subWindow.soundSubTab === "entrada" || subWindow.theme.micLoopbackActive },
                { id: "estudio",   icon: "sliders",                                                                             label: "Estudio DSP", active: subWindow.soundSubTab === "estudio" || subWindow.theme.audioOverampEnabled || subWindow.theme.audioQuantum > 0 },
                { id: "refresh",   icon: "refresh",                                                                             label: "Sondear",     active: false },
                { id: "mute",      icon: subWindow.theme.audioMuted ? "volume-x" : "volume-3",                                  label: subWindow.theme.audioMuted ? "Mudo" : (subWindow.theme.volumePct + "%"), active: !subWindow.theme.audioMuted }
            ];
        }
        if (isKeyboard) {
            return [
                { id: "layouts",  icon: "keyboard", label: "Mapas XKB", active: subWindow.kbSubTab === "layouts" },
                { id: "cadencia", icon: "speed",    label: "Cadencia",  active: subWindow.kbSubTab === "cadencia" || subWindow.theme.hyprKbRepeatRate > 35 },
                { id: "touchpad", icon: "sliders",  label: "Touchpad",  active: subWindow.kbSubTab === "touchpad" },
                { id: "switch",   icon: "globe",    label: "Mapa " + subWindow.theme.kbShortLabel, active: true },
                { id: "numlock",  icon: subWindow.theme.hyprNumlockByDefault ? "check" : "lock", label: subWindow.theme.hyprNumlockByDefault ? "Num Auto" : "Num Off", active: subWindow.theme.hyprNumlockByDefault || subWindow.theme.numLockActive }
            ];
        }
        if (isBattery) {
            return [
                { id: "nucleos",  icon: "cpu",         label: "Cómputo",  active: subWindow.batSubTab === "nucleos" },
                { id: "turbinas", icon: "wind",        label: "Turbinas", active: subWindow.batSubTab === "turbinas" || !subWindow.theme.nbfcAuto },
                { id: "termica",  icon: "thermometer", label: "Térmica",  active: subWindow.batSubTab === "termica" || subWindow.theme.cpuTempC >= 75 },
                { id: "procesos", icon: "activity",    label: "Procesos", active: subWindow.batSubTab === "procesos" },
                { id: "refresh",  icon: "refresh",     label: "Sondear",  active: subWindow.theme.telemetryProc.running },
                { id: "lock",     icon: "lock",        label: "Bloquear", active: false }
            ];
        }
        if (isCalendar) {
            return [
                { id: "almanaque", icon: "calendar",  label: "Almanaque", active: subWindow.calSubTab === "almanaque" },
                { id: "agenda",    icon: "notas",     label: "Agenda (" + subWindow.theme.selectedDayReminders.length + ")", active: subWindow.calSubTab === "agenda" || subWindow.theme.selectedDayReminders.length > 0 },
                { id: "nuevo",     icon: "plus",      label: "Programar", active: subWindow.calSubTab === "nuevo" || subWindow.calInputEditing },
                { id: "hoy",       icon: "crosshair", label: "Ir a Hoy",  active: subWindow.theme.calSelectedDateIso === subWindow.theme.todayIso },
                { id: "clima",     icon: "clock",     label: "Clima/Hora", active: false }
            ];
        }
        if (isClock) {
            return [
                { id: "pronostico", icon: subWindow.theme.weatherIcon || "sun-moon", label: "Pronóstico", active: subWindow.clockSubTab === "pronostico" },
                { id: "atmosfera",  icon: "thermometer",                             label: "Atmósfera",  active: subWindow.clockSubTab === "atmosfera" },
                { id: "mundial",    icon: "globe",                                   label: "Husos UTC",  active: subWindow.clockSubTab === "mundial" },
                { id: "formato",    icon: "clock",                                   label: subWindow.theme.clock24h ? "Modo 24h" : "Modo 12h", active: subWindow.theme.clock24h },
                { id: "refresh",    icon: "refresh",                                 label: subWindow.theme.weatherLoading ? "Sondeando" : "Actualizar", active: subWindow.theme.weatherLoading }
            ];
        }
        return [
            { id: "sub_wifi",      icon: subWindow.theme.ethernetConnected ? "ethernet" : "wifi", label: "Red",        active: subWindow.theme.wifiEnabled || subWindow.theme.ethernetConnected },
            { id: "sub_bluetooth", icon: "bluetooth",                                             label: "Bluetooth",  active: subWindow.theme.btEnabled },
            { id: "sub_sound",     icon: subWindow.theme.volumeIconName,                          label: "Sonido",     active: !subWindow.theme.audioMuted },
            { id: "sub_keyboard",  icon: "globe",                                                 label: "Teclado",    active: true },
            { id: "sub_battery",   icon: subWindow.theme.batteryIconName,                         label: "Energía",    active: subWindow.theme.powerProfile === "performance" || subWindow.theme.batteryCharging },
            { id: "sub_calendar",  icon: "calendar",                                              label: "Calendario", active: subWindow.theme.selectedDayReminders.length > 0 },
            { id: "sub_clock",     icon: "clock",                                                 label: "Clima",      active: true }
        ];
    }

    readonly property int canonicalDockIndex: {
        if (isTrayMenu) {
            return 0;
        }
        if (isNotifications) {
            const tabs = ["todas", "criticas", "apps", "config"];
            const idx = tabs.indexOf(notifSubTab);
            return idx >= 0 ? idx : 0;
        }
        if (isWifi) {
            const tabs = ["redes", "velocidad", "dns", "gaming"];
            const idx = tabs.indexOf(wifiSubTab);
            return idx >= 0 ? idx : 0;
        }
        if (isBluetooth) {
            const tabs = ["dispositivos", "audio", "adaptador"];
            const idx = tabs.indexOf(btSubTab);
            return idx >= 0 ? idx : 0;
        }
        if (isSound) {
            const tabs = ["salida", "mezclador", "entrada", "estudio"];
            const idx = tabs.indexOf(soundSubTab);
            return idx >= 0 ? idx : 0;
        }
        if (isKeyboard) {
            const tabs = ["layouts", "cadencia", "touchpad"];
            const idx = tabs.indexOf(kbSubTab);
            return idx >= 0 ? idx : 0;
        }
        if (isBattery) {
            const tabs = ["nucleos", "turbinas", "termica", "procesos"];
            const idx = tabs.indexOf(batSubTab);
            return idx >= 0 ? idx : 0;
        }
        if (isCalendar) {
            const tabs = ["almanaque", "agenda", "nuevo"];
            const idx = tabs.indexOf(calSubTab);
            return idx >= 0 ? idx : 0;
        }
        if (isClock) {
            const tabs = ["pronostico", "atmosfera", "mundial"];
            const idx = tabs.indexOf(clockSubTab);
            return idx >= 0 ? idx : 0;
        }
        const ov = theme.activeOverlay;
        for (let i = 0; i < topDockItems.length; i++) {
            if (topDockItems[i].id === ov) return i;
        }
        return 0;
    }

    property int hoveredDockIndex: -1
    readonly property int selectedDockIndex: (hoveredDockIndex >= 0 && hoveredDockIndex < topDockItems.length)
        ? hoveredDockIndex
        : canonicalDockIndex
    property int bubbleActiveIndex: canonicalDockIndex
    readonly property real targetNotchX: getSubNotchCenterX(selectedDockIndex)
    property real animNotchX: targetNotchX
    property real cradleDepth: 1.0
    property real bubbleLift: 1.0
    property real bubbleScale: 1.0
    property real bubbleIconScale: 1.0

    Behavior on animNotchX {
        enabled: subWindow.isOpen
        NumberAnimation {
            duration: 320
            easing.type: Easing.OutCubic
        }
    }

    onAnimNotchXChanged: if (subBgCanvas) subBgCanvas.requestPaint()
    onCradleDepthChanged: if (subBgCanvas) subBgCanvas.requestPaint()

    function snapSubNotch() {
        hoveredDockIndex = -1;
        staggerEpoch++;
        if (isOpen) {
            subNotchMorphAnim.restart();
            cardOpenAnim.restart();
        } else {
            subNotchMorphAnim.stop();
            bubbleActiveIndex = canonicalDockIndex;
            cradleDepth = 1.0;
            bubbleLift = 1.0;
            bubbleScale = 1.0;
            bubbleIconScale = 1.0;
        }
        if (subBgCanvas) subBgCanvas.requestPaint();
    }

    onIsTrayMenuChanged: if (isTrayMenu) snapSubNotch()
    onIsWifiChanged: if (isWifi) snapSubNotch()
    onIsBluetoothChanged: if (isBluetooth) snapSubNotch()
    onIsSoundChanged: if (isSound) snapSubNotch()
    onIsKeyboardChanged: if (isKeyboard) snapSubNotch()
    onIsBatteryChanged: {
        if (isBattery) {
            if (theme.batRequestedTab.length > 0) {
                batSubTab = theme.batRequestedTab;
                theme.batRequestedTab = "";
            }
            theme.nbfcStatusProc.running = true;
            snapSubNotch();
        }
    }
    onIsCalendarChanged: {
        if (!isCalendar) calInputEditing = false;
        else snapSubNotch();
    }
    onIsClockChanged: if (isClock) snapSubNotch()
    onIsNotificationsChanged: {
        if (isNotifications) {
            if (theme.notifRequestedSubTab.length > 0) {
                notifSubTab = theme.notifRequestedSubTab;
                theme.notifRequestedSubTab = "";
            }
            snapSubNotch();
        }
    }

    function getSubNotchCenterX(idx) {
        const n = topDockItems.length;
        if (n <= 0) return implicitWidth * 0.5;
        const clamped = Math.max(0, Math.min(n - 1, idx));
        const itemW = (isWifi || isSound || isBattery) ? 58 : ((isBluetooth || isKeyboard || isCalendar || isClock || isTrayMenu || isNotifications) ? 64 : 48);
        const gap = 8;
        const totalW = n * itemW + (n - 1) * gap;
        const startX = (implicitWidth - totalW) * 0.5;
        return startX + clamped * (itemW + gap) + itemW * 0.5;
    }

    onSelectedDockIndexChanged: {
        if (!isOpen) {
            subNotchMorphAnim.stop();
            bubbleActiveIndex = selectedDockIndex;
            cradleDepth = 1.0;
            bubbleLift = 1.0;
            bubbleScale = 1.0;
            bubbleIconScale = 1.0;
        } else {
            subNotchMorphAnim.restart();
        }
    }

    Component.onCompleted: {
        if (isBattery) {
            if (theme.batRequestedTab.length > 0) {
                batSubTab = theme.batRequestedTab;
                theme.batRequestedTab = "";
            }
            theme.nbfcStatusProc.running = true;
        }
        if (isNotifications && theme.notifRequestedSubTab.length > 0) {
            notifSubTab = theme.notifRequestedSubTab;
            theme.notifRequestedSubTab = "";
        }
        if (isOpen && !calInputEditing && pendingWifiSsid.length === 0) {
            subModalCard.forceActiveFocus();
        }
        snapSubNotch();
        if (isOpen) {
            scheduleFullRepaint();
        }
    }

    SequentialAnimation {
        id: subNotchMorphAnim
        ParallelAnimation {
            NumberAnimation { target: subWindow; property: "bubbleLift"; to: -0.10; duration: 80; easing.type: Easing.InQuad }
            NumberAnimation { target: subWindow; property: "bubbleScale"; to: 0.25; duration: 80; easing.type: Easing.InQuad }
            NumberAnimation { target: subWindow; property: "bubbleIconScale"; to: 0.0; duration: 65; easing.type: Easing.InQuad }
            NumberAnimation { target: subWindow; property: "cradleDepth"; to: -0.35; duration: 80; easing.type: Easing.OutQuad }
        }
        ScriptAction {
            script: {
                subWindow.bubbleActiveIndex = subWindow.selectedDockIndex;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: subWindow; property: "bubbleLift"; to: 1.0; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
            NumberAnimation { target: subWindow; property: "bubbleScale"; to: 1.0; duration: 210; easing.type: Easing.OutBack; easing.overshoot: 1.28 }
            NumberAnimation { target: subWindow; property: "cradleDepth"; to: 1.0; duration: 210; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
            SequentialAnimation {
                PauseAnimation { duration: 30 }
                NumberAnimation { target: subWindow; property: "bubbleIconScale"; to: 1.0; duration: 175; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
            }
        }
    }

    Connections {
        target: subWindow.theme
        function onNetRxHistoryChanged() {
            if (subWindow.isWifi && wifiSubLoader.item) {
                if (wifiSubLoader.item.trafficCanvas) wifiSubLoader.item.trafficCanvas.requestPaint();
                if (wifiSubLoader.item.radarCanvas) wifiSubLoader.item.radarCanvas.requestPaint();
            }
        }
        function onWifiSignalPctChanged() {
            if (subWindow.isWifi && wifiSubLoader.item && wifiSubLoader.item.radarCanvas) wifiSubLoader.item.radarCanvas.requestPaint();
        }
        function onWifiEnabledChanged() {
            if (subWindow.isWifi && wifiSubLoader.item && wifiSubLoader.item.radarCanvas) wifiSubLoader.item.radarCanvas.requestPaint();
        }
        function onBtEnabledChanged() {
            if (subWindow.isBluetooth && btSubLoader.item && btSubLoader.item.orbitCanvas) btSubLoader.item.orbitCanvas.requestPaint();
        }
        function onBtDevicesChanged() {
            if (subWindow.isBluetooth && btSubLoader.item && btSubLoader.item.orbitCanvas) btSubLoader.item.orbitCanvas.requestPaint();
        }
        function onBtAudioProfileChanged() {
            if (subWindow.isBluetooth && btSubLoader.item && btSubLoader.item.orbitCanvas) btSubLoader.item.orbitCanvas.requestPaint();
        }
        function onVolumePctChanged() {
            if (subWindow.isSound && soundSubLoader.item && soundSubLoader.item.rotaryCanvas) soundSubLoader.item.rotaryCanvas.requestPaint();
        }
        function onAudioMutedChanged() {
            if (subWindow.isSound && soundSubLoader.item && soundSubLoader.item.rotaryCanvas) soundSubLoader.item.rotaryCanvas.requestPaint();
        }
        function onAudioOverampEnabledChanged() {
            if (subWindow.isSound && soundSubLoader.item && soundSubLoader.item.rotaryCanvas) soundSubLoader.item.rotaryCanvas.requestPaint();
        }
        function onAudioBeatEpochChanged() {
            if (subWindow.isOpen && subWindow.isSound && subBgCanvas) {
                const power = Math.max(0.24, Math.min(0.55, 0.24 + (subWindow.theme.audioBassLevel || 0) * 0.38));
                subBgCanvas.triggerImpulse("char", power);
            }
        }
        function onKbFullNameChanged() {
            if (subWindow.isKeyboard && kbSubLoader.item && kbSubLoader.item.matrixCanvas) kbSubLoader.item.matrixCanvas.requestPaint();
        }
        function onCapsLockActiveChanged() {
            if (subWindow.isKeyboard && kbSubLoader.item && kbSubLoader.item.matrixCanvas) kbSubLoader.item.matrixCanvas.requestPaint();
        }
        function onNumLockActiveChanged() {
            if (subWindow.isKeyboard && kbSubLoader.item && kbSubLoader.item.matrixCanvas) kbSubLoader.item.matrixCanvas.requestPaint();
        }
        function onHyprKbRepeatRateChanged() {
            if (subWindow.isKeyboard && kbSubLoader.item && kbSubLoader.item.matrixCanvas) kbSubLoader.item.matrixCanvas.requestPaint();
        }
        function onBatteryPctChanged() {
            if (subWindow.isBattery && batSubLoader.item && batSubLoader.item.reactorCanvas) batSubLoader.item.reactorCanvas.requestPaint();
        }
        function onApuWattsChanged() {
            if (subWindow.isBattery && batSubLoader.item && batSubLoader.item.reactorCanvas) batSubLoader.item.reactorCanvas.requestPaint();
        }
        function onDgpuWattsChanged() {
            if (subWindow.isBattery && batSubLoader.item && batSubLoader.item.reactorCanvas) batSubLoader.item.reactorCanvas.requestPaint();
        }
        function onPowerProfileChanged() {
            if (subWindow.isBattery && batSubLoader.item && batSubLoader.item.reactorCanvas) batSubLoader.item.reactorCanvas.requestPaint();
        }
        function onCalSelectedDateIsoChanged() {
            if (subWindow.isCalendar && calSubLoader.item && calSubLoader.item.almanacCanvas) calSubLoader.item.almanacCanvas.requestPaint();
        }
        function onCalendarRemindersChanged() {
            if (subWindow.isCalendar && calSubLoader.item && calSubLoader.item.almanacCanvas) calSubLoader.item.almanacCanvas.requestPaint();
        }
        function onLiveNowChanged() {
            if (subWindow.isClock && clockSubLoader.item && clockSubLoader.item.chronoCanvas) clockSubLoader.item.chronoCanvas.requestPaint();
        }
        function onWeatherHourlyChanged() {
            if (subWindow.isClock && clockSubLoader.item && clockSubLoader.item.tempCurveCanvas) clockSubLoader.item.tempCurveCanvas.requestPaint();
        }
        function onWeatherIsDayChanged() {
            if (subWindow.isClock && clockSubLoader.item && clockSubLoader.item.chronoCanvas) clockSubLoader.item.chronoCanvas.requestPaint();
        }
        function onNotificationsListChanged() {
            if (subWindow.isNotifications && notifSubLoader.item && notifSubLoader.item.pulseCanvas) notifSubLoader.item.pulseCanvas.requestPaint();
        }
        function onDndActiveChanged() {
            if (subWindow.isNotifications && notifSubLoader.item && notifSubLoader.item.pulseCanvas) notifSubLoader.item.pulseCanvas.requestPaint();
        }
        function onNotifRequestedSubTabChanged() {
            if (subWindow.theme.notifRequestedSubTab.length > 0) {
                subWindow.notifSubTab = subWindow.theme.notifRequestedSubTab;
                subWindow.theme.notifRequestedSubTab = "";
            }
        }
    }

    function triggerSubDockItem(item) {
        if (!item) return;
        if (subWindow.isNotifications) {
            if (item.id === "dnd") {
                subWindow.theme.toggleDnd();
                if (notifSubLoader.item && notifSubLoader.item.pulseCanvas) notifSubLoader.item.pulseCanvas.requestPaint();
            } else if (item.id === "action") {
                if (subWindow.theme.notificationCount > 0) subWindow.theme.clearAllNotifications();
                else subWindow.theme.sendTestNotification();
                if (notifSubLoader.item && notifSubLoader.item.pulseCanvas) notifSubLoader.item.pulseCanvas.requestPaint();
            } else {
                if (item.id !== "todas") subWindow.notifAppFilter = "";
                subWindow.notifSubTab = item.id;
                if (notifSubLoader.item && notifSubLoader.item.pulseCanvas) notifSubLoader.item.pulseCanvas.requestPaint();
            }
            return;
        }
        if (subWindow.isWifi) {
            if (item.id === "scan") {
                subWindow.wifiSubTab = "redes";
                subWindow.theme.rescanWifi();
            } else if (item.id === "power") {
                subWindow.theme.toggleWifi();
            } else {
                subWindow.wifiSubTab = item.id;
                if (item.id === "velocidad" && wifiSubLoader.item && wifiSubLoader.item.trafficCanvas) wifiSubLoader.item.trafficCanvas.requestPaint();
            }
            return;
        }
        if (subWindow.isBluetooth) {
            if (item.id === "scan") {
                subWindow.btSubTab = "dispositivos";
                subWindow.theme.rescanBluetooth();
            } else if (item.id === "power") {
                subWindow.theme.toggleBluetooth();
            } else {
                subWindow.btSubTab = item.id;
                if (btSubLoader.item && btSubLoader.item.orbitCanvas) btSubLoader.item.orbitCanvas.requestPaint();
            }
            return;
        }
        if (subWindow.isSound) {
            if (item.id === "refresh") {
                subWindow.theme.refreshAudioDevices();
                subWindow.theme.showAudioFeedback("Dispositivos de audio actualizados");
            } else if (item.id === "mute") {
                subWindow.theme.toggleMute();
            } else {
                subWindow.soundSubTab = item.id;
                if (soundSubLoader.item && soundSubLoader.item.rotaryCanvas) soundSubLoader.item.rotaryCanvas.requestPaint();
            }
            return;
        }
        if (subWindow.isKeyboard) {
            if (item.id === "switch") {
                subWindow.theme.switchKeyboardLayout();
                if (kbSubLoader.item && kbSubLoader.item.matrixCanvas) kbSubLoader.item.matrixCanvas.requestPaint();
            } else if (item.id === "numlock") {
                subWindow.theme.toggleHyprNumlockDefault();
                if (kbSubLoader.item && kbSubLoader.item.matrixCanvas) kbSubLoader.item.matrixCanvas.requestPaint();
            } else {
                subWindow.kbSubTab = item.id;
                if (kbSubLoader.item && kbSubLoader.item.matrixCanvas) kbSubLoader.item.matrixCanvas.requestPaint();
            }
            return;
        }
        if (subWindow.isBattery) {
            if (item.id === "refresh") {
                subWindow.theme.telemetryProc.running = true;
                subWindow.theme.powerProfileProc.running = true;
                subWindow.theme.nbfcStatusProc.running = true;
            } else if (item.id === "lock") {
                subWindow.theme.lockSession();
            } else {
                subWindow.batSubTab = item.id;
                if (item.id === "turbinas") subWindow.theme.nbfcStatusProc.running = true;
                if (batSubLoader.item && batSubLoader.item.reactorCanvas) batSubLoader.item.reactorCanvas.requestPaint();
            }
            return;
        }
        if (subWindow.isCalendar) {
            if (item.id === "hoy") {
                subWindow.theme.jumpCalendarToToday();
                if (calSubLoader.item && calSubLoader.item.almanacCanvas) calSubLoader.item.almanacCanvas.requestPaint();
            } else if (item.id === "clima") {
                subWindow.theme.activeOverlay = "sub_clock";
            } else {
                subWindow.calSubTab = item.id;
                if (item.id === "nuevo") {
                    subWindow.calInputEditing = true;
                }
                if (calSubLoader.item && calSubLoader.item.almanacCanvas) calSubLoader.item.almanacCanvas.requestPaint();
            }
            return;
        }
        if (subWindow.isClock) {
            if (item.id === "formato") {
                subWindow.theme.clock24h = !subWindow.theme.clock24h;
                if (clockSubLoader.item && clockSubLoader.item.chronoCanvas) clockSubLoader.item.chronoCanvas.requestPaint();
            } else if (item.id === "refresh") {
                subWindow.theme.refreshWeather();
            } else {
                subWindow.clockSubTab = item.id;
                if (clockSubLoader.item && clockSubLoader.item.chronoCanvas) clockSubLoader.item.chronoCanvas.requestPaint();
                if (clockSubLoader.item && clockSubLoader.item.tempCurveCanvas) clockSubLoader.item.tempCurveCanvas.requestPaint();
            }
            return;
        }
        if (subWindow.isTrayMenu) {
            if (item.id === "focus") {
                if (subWindow.theme.trayMenuSniItem) {
                    subWindow.theme.trayMenuSniItem.activate();
                }
                subWindow.theme.focusBackgroundToplevel(subWindow.theme.trayMenuToplevel, subWindow.theme.trayMenuAppId);
            } else if (item.id === "super_s") {
                subWindow.theme.moveBackgroundToplevelToSpecial("special");
            } else if (item.id === "close") {
                subWindow.theme.closeBackgroundToplevel();
            } else if (trayMenuSubLoader.item && trayMenuSubLoader.item.heroCanvas) {
                trayMenuSubLoader.item.heroCanvas.requestPaint();
            }
            return;
        }
        if (subWindow.theme.activeOverlay !== item.id) {
            subWindow.theme.activeOverlay = item.id;
        }
    }

    // =========================================================================
    // MOTOR GEOMÉTRICO WWDC25 (UNIONES TANGENTES G¹ + MUESCA BÉZIER S-CURVE)
    // =========================================================================
    function drawWWDC25CapsuleNotch(
        ctx,
        xL, xR, yTop, yBot, R,
        fillCol, strokeCol, lineW,
        notchCX, notchHalfW, notchDepth
    ) {
        const hasNotch = (notchDepth > 0 && notchHalfW > 0 && (xR - xL - 2 * R) >= notchHalfW * 1.5);
        ctx.save();
        ctx.beginPath();
        ctx.moveTo(xL + R, yTop);
        if (hasNotch) {
            const hw = Math.min(notchHalfW, (xR - xL - 2 * R) * 0.46);
            const nMid = Math.max(xL + R + hw, Math.min(xR - R - hw, notchCX));
            const nStart = nMid - hw;
            const nEnd = nMid + hw;
            ctx.lineTo(nStart, yTop);
            ctx.bezierCurveTo(
                nStart + hw * 0.45, yTop,
                nMid - hw * 0.48, yTop + notchDepth,
                nMid, yTop + notchDepth
            );
            ctx.bezierCurveTo(
                nMid + hw * 0.48, yTop + notchDepth,
                nEnd - hw * 0.45, yTop,
                nEnd, yTop
            );
        }
        ctx.lineTo(xR - R, yTop);
        ctx.arc(xR - R, yTop + R, R, -Math.PI * 0.5, 0, false);
        ctx.lineTo(xR, yBot - R);
        ctx.arc(xR - R, yBot - R, R, 0, Math.PI * 0.5, false);
        ctx.lineTo(xL + R, yBot);
        ctx.arc(xL + R, yBot - R, R, Math.PI * 0.5, Math.PI, false);
        ctx.lineTo(xL, yTop + R);
        ctx.arc(xL + R, yTop + R, R, Math.PI, Math.PI * 1.5, false);
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    function drawWWDC25Union2(
        ctx,
        x1L, x1R, R1,
        x2L, x2R, R2,
        yc, Rc,
        fillCol, strokeCol, lineW,
        topNotchCX, topNotchHalfW, topNotchDepth
    ) {
        const d = Math.max(1.0, x2L - x1R);
        const D1 = R1 + Rc;
        const D2 = R2 + Rc;
        const safeD = Math.min(d, D1 + D2 - 1.2);
        const a = (D1 * D1 - D2 * D2 + safeD * safeD) / (2.0 * safeD);
        const h = Math.sqrt(Math.max(1.0, D1 * D1 - a * a));
        const alpha1 = Math.atan2(h, a);
        const alpha2 = Math.atan2(h, safeD - a);

        const topY1 = yc - R1;
        const topY2 = yc - R2;
        const hasNotch1 = (topNotchDepth > 0 && topNotchHalfW > 0 && topNotchCX >= x1L - 4 && topNotchCX <= x1R + 4 && (x1R - x1L) >= topNotchHalfW * 1.5);
        const hasNotch2 = (!hasNotch1 && topNotchDepth > 0 && topNotchHalfW > 0 && (x2R - x2L) >= topNotchHalfW * 1.5);

        ctx.save();
        ctx.beginPath();
        if (x1R > x1L + 0.5) {
            ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
            if (hasNotch1) {
                const hw = Math.min(topNotchHalfW, (x1R - x1L) * 0.46);
                const nMid = Math.max(x1L + hw, Math.min(x1R - hw, topNotchCX));
                const nStart = nMid - hw;
                const nEnd = nMid + hw;
                ctx.lineTo(nStart, topY1);
                ctx.bezierCurveTo(
                    nStart + hw * 0.45, topY1,
                    nMid - hw * 0.48, topY1 + topNotchDepth,
                    nMid, topY1 + topNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid + hw * 0.48, topY1 + topNotchDepth,
                    nEnd - hw * 0.45, topY1,
                    nEnd, topY1
                );
            }
            ctx.lineTo(x1R, topY1);
            ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        } else {
            ctx.arc(x1L, yc, R1, alpha1, -alpha1, false);
        }

        // Cuello cóncavo superior G¹
        ctx.arc(x1R + a, yc - h, Rc, Math.PI - alpha1, alpha2, true);

        // Lóbulo 2 derecho
        if (x2R > x2L + 0.5) {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, -Math.PI * 0.5, false);
            if (hasNotch2) {
                const hw2 = Math.min(topNotchHalfW, (x2R - x2L) * 0.46);
                const nMid2 = Math.max(x2L + hw2, Math.min(x2R - hw2, topNotchCX));
                const nStart2 = nMid2 - hw2;
                const nEnd2 = nMid2 + hw2;
                ctx.lineTo(nStart2, topY2);
                ctx.bezierCurveTo(
                    nStart2 + hw2 * 0.45, topY2,
                    nMid2 - hw2 * 0.48, topY2 + topNotchDepth,
                    nMid2, topY2 + topNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid2 + hw2 * 0.48, topY2 + topNotchDepth,
                    nEnd2 - hw2 * 0.45, topY2,
                    nEnd2, topY2
                );
            }
            ctx.lineTo(x2R, topY2);
            ctx.arc(x2R, yc, R2, -Math.PI * 0.5, Math.PI * 0.5, false);
            ctx.lineTo(x2L, yc + R2);
            ctx.arc(x2L, yc, R2, Math.PI * 0.5, Math.PI - alpha2, false);
        } else {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, Math.PI - alpha2, false);
        }

        // Cuello cóncavo inferior G¹
        ctx.arc(x1R + a, yc + h, Rc, -alpha2, -Math.PI + alpha1, true);

        if (x1R > x1L + 0.5) {
            ctx.arc(x1R, yc, R1, alpha1, Math.PI * 0.5, false);
            ctx.lineTo(x1L, yc + R1);
        }
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    function drawWWDC25Union3(
        ctx,
        x1L, x1R, R1,
        x2L, x2R, R2,
        x3L, x3R, R3,
        yc, Rc,
        fillCol, strokeCol, lineW,
        midNotchCX, midNotchHalfW, midNotchDepth
    ) {
        const d12 = Math.max(1.0, x2L - x1R);
        const D1 = R1 + Rc;
        const D2L = R2 + Rc;
        const safeD12 = Math.min(d12, D1 + D2L - 1.2);
        const a12 = (D1 * D1 - D2L * D2L + safeD12 * safeD12) / (2.0 * safeD12);
        const h12 = Math.sqrt(Math.max(1.0, D1 * D1 - a12 * a12));
        const alpha1 = Math.atan2(h12, a12);
        const beta2L = Math.atan2(h12, safeD12 - a12);

        const d23 = Math.max(1.0, x3L - x2R);
        const D2R = R2 + Rc;
        const D3 = R3 + Rc;
        const safeD23 = Math.min(d23, D2R + D3 - 1.2);
        const a23 = (D2R * D2R - D3 * D3 + safeD23 * safeD23) / (2.0 * safeD23);
        const h23 = Math.sqrt(Math.max(1.0, D2R * D2R - a23 * a23));
        const alpha2R = Math.atan2(h23, a23);
        const beta3 = Math.atan2(h23, safeD23 - a23);

        const topY2 = yc - R2;
        const hasMidNotch = (midNotchDepth > 0 && midNotchHalfW > 0 && (x2R - x2L) >= midNotchHalfW * 1.5);

        ctx.save();
        ctx.beginPath();

        if (x1R > x1L + 0.5) {
            ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
            ctx.lineTo(x1R, yc - R1);
            ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        } else {
            ctx.arc(x1L, yc, R1, alpha1, -alpha1, false);
        }

        ctx.arc(x1R + a12, yc - h12, Rc, Math.PI - alpha1, beta2L, true);

        if (x2R > x2L + 0.5) {
            ctx.arc(x2L, yc, R2, -Math.PI + beta2L, -Math.PI * 0.5, false);
            if (hasMidNotch) {
                const hw = Math.min(midNotchHalfW, (x2R - x2L) * 0.46);
                const nMid = Math.max(x2L + hw, Math.min(x2R - hw, midNotchCX));
                const nStart = nMid - hw;
                const nEnd = nMid + hw;
                ctx.lineTo(nStart, topY2);
                ctx.bezierCurveTo(
                    nStart + hw * 0.45, topY2,
                    nMid - hw * 0.48, topY2 + midNotchDepth,
                    nMid, topY2 + midNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid + hw * 0.48, topY2 + midNotchDepth,
                    nEnd - hw * 0.45, topY2,
                    nEnd, topY2
                );
            }
            ctx.lineTo(x2R, topY2);
            ctx.arc(x2R, yc, R2, -Math.PI * 0.5, -alpha2R, false);
        } else {
            ctx.arc(x2L, yc, R2, -Math.PI + beta2L, -alpha2R, false);
        }

        ctx.arc(x2R + a23, yc - h23, Rc, Math.PI - alpha2R, beta3, true);

        if (x3R > x3L + 0.5) {
            ctx.arc(x3L, yc, R3, -Math.PI + beta3, -Math.PI * 0.5, false);
            ctx.lineTo(x3R, yc - R3);
            ctx.arc(x3R, yc, R3, -Math.PI * 0.5, Math.PI * 0.5, false);
            ctx.lineTo(x3L, yc + R3);
            ctx.arc(x3L, yc, R3, Math.PI * 0.5, Math.PI - beta3, false);
        } else {
            ctx.arc(x3L, yc, R3, -Math.PI + beta3, Math.PI - beta3, false);
        }

        ctx.arc(x2R + a23, yc + h23, Rc, -beta3, -Math.PI + alpha2R, true);

        if (x2R > x2L + 0.5) {
            ctx.arc(x2R, yc, R2, alpha2R, Math.PI * 0.5, false);
            ctx.lineTo(x2L, yc + R2);
            ctx.arc(x2L, yc, R2, Math.PI * 0.5, Math.PI - beta2L, false);
        } else {
            ctx.arc(x2L, yc, R2, alpha2R, Math.PI - beta2L, false);
        }

        ctx.arc(x1R + a12, yc + h12, Rc, -beta2L, -Math.PI + alpha1, true);

        if (x1R > x1L + 0.5) {
            ctx.arc(x1R, yc, R1, alpha1, Math.PI * 0.5, false);
            ctx.lineTo(x1L, yc + R1);
        }
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    function drawWWDC25CircleChain(
        ctx,
        count, startX, stepX, R, yc, Rc,
        fillCol, strokeCol, lineW
    ) {
        if (count < 2) return;
        const D = R + Rc;
        const safeD = Math.min(Math.max(1.0, stepX), 2.0 * D - 1.2);
        const a = safeD * 0.5;
        const h = Math.sqrt(Math.max(1.0, D * D - a * a));
        const alpha = Math.atan2(h, a);

        ctx.save();
        ctx.beginPath();
        ctx.arc(startX, yc, R, alpha, -alpha, false);

        for (let i = 0; i < count - 1; i++) {
            const cx = startX + i * stepX;
            ctx.arc(cx + a, yc - h, Rc, Math.PI - alpha, alpha, true);
            const nextCX = startX + (i + 1) * stepX;
            if (i + 1 < count - 1) {
                ctx.arc(nextCX, yc, R, -Math.PI + alpha, -alpha, false);
            } else {
                ctx.arc(nextCX, yc, R, -Math.PI + alpha, Math.PI - alpha, false);
            }
        }

        for (let j = count - 2; j >= 0; j--) {
            const cxB = startX + j * stepX;
            ctx.arc(cxB + a, yc + h, Rc, -alpha, -Math.PI + alpha, true);
            if (j > 0) {
                ctx.arc(cxB, yc, R, alpha, Math.PI - alpha, false);
            }
        }

        ctx.closePath();
        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    Item {
        id: subModalCard
        anchors.fill: parent
        focus: true
        property real openOffsetY: 0
        property real openScale: 1.0
        transform: [
            Scale {
                origin.x: subModalCard.width * 0.5
                origin.y: subWindow.theme.barPosition === "top" ? 0 : subModalCard.height
                xScale: subModalCard.openScale
                yScale: subModalCard.openScale
            },
            Translate { y: subModalCard.openOffsetY }
        ]

        ParallelAnimation {
            id: cardOpenAnim
            NumberAnimation {
                target: subModalCard
                property: "opacity"
                from: 0.0
                to: 1.0
                duration: 185
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: subModalCard
                property: "openOffsetY"
                from: subWindow.theme.barPosition === "top" ? -14 : 14
                to: 0
                duration: 260
                easing.type: Easing.OutBack
                easing.overshoot: 1.18
            }
            NumberAnimation {
                target: subModalCard
                property: "openScale"
                from: 0.962
                to: 1.0
                duration: 260
                easing.type: Easing.OutBack
                easing.overshoot: 1.22
            }
        }

        NimboWaveVessel {
            id: subBgCanvas
            anchors.fill: parent
            theme: subWindow.theme
            vesselActive: subWindow.isOpen
            continuousBreathing: true
            mode: "card"
            edgeOffset: subWindow.bubbleOverflow
            cornerRadius: Math.min(24, subWindow.theme.windowRadius)
            hasCrater: true
            notchCenter: subWindow.animNotchX
            cradleDepth: subWindow.cradleDepth
            maxCraterDepth: 32.0
            craterHalfSpan: 52.0
            fillColor: subWindow.theme.surfaceBar
            strokeColor: subWindow.theme.borderSubtle
            dangerState: subWindow.isNotifications && subWindow.criticalNotificationsCount > 0
        }

        // Burbuja circular flotante en el cráter Bézier (18 px de aire concéntrico)
        Rectangle {
            id: subFloatingBubble
            visible: subWindow.bubbleScale > 0.02
            width: 46
            height: 46
            radius: 23
            x: subWindow.animNotchX - width * 0.5
            y: (subWindow.bubbleOverflow + 5) - subWindow.bubbleLift * 37
            scale: subWindow.bubbleScale
            z: 10
            readonly property var curDockItem: subWindow.topDockItems[subWindow.bubbleActiveIndex] || subWindow.topDockItems[0]
            color: (curDockItem && curDockItem.active) ? subWindow.theme.accent : subWindow.theme.surfaceElevated
            border.width: (curDockItem && curDockItem.active) ? 0 : 1
            border.color: subWindow.theme.borderSubtle

            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

            NimboIcon {
                anchors.centerIn: parent
                name: subFloatingBubble.curDockItem ? subFloatingBubble.curDockItem.icon : "wifi"
                iconSize: 20
                wifiBars: subWindow.theme.wifiSignalBars
                scale: subWindow.bubbleIconScale
                iconColor: (subFloatingBubble.curDockItem && subFloatingBubble.curDockItem.active)
                    ? subWindow.theme.pureWhite
                    : subWindow.theme.textPrimary
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: subWindow.triggerSubDockItem(subFloatingBubble.curDockItem)
            }
        }

        // Dock superior de módulos bajo el cráter Bézier (iconos libres + etiquetas editoriales + puntos de 4 px)
        Item {
            id: subTopDockWrap
            visible: true
            z: 5
            width: parent.width - 44
            height: 54
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: subWindow.bubbleOverflow + 8

            HoverHandler {
                id: subTopDockHover
                onHoveredChanged: {
                    if (!hovered) {
                        subWindow.hoveredDockIndex = -1;
                    }
                }
            }

            Row {
                id: subTopDockRow
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8

                Repeater {
                    model: subWindow.topDockItems.length
                    delegate: Item {
                        required property int index
                        readonly property var modelData: subWindow.topDockItems[index] || ({ id: "", icon: "", label: "", active: false })
                        width: (subWindow.isWifi || subWindow.isSound || subWindow.isBattery) ? 58 : ((subWindow.isBluetooth || subWindow.isKeyboard || subWindow.isCalendar || subWindow.isClock || subWindow.isTrayMenu || subWindow.isNotifications) ? 64 : 48)
                        height: 46
                        readonly property bool isSelected: index === subWindow.selectedDockIndex

                        NimboIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.isSelected ? -4 : (subDockMouse.containsMouse ? 4 : 6)
                            name: modelData.icon
                            iconSize: 17
                            wifiBars: subWindow.theme.wifiSignalBars
                            opacity: parent.isSelected ? 0.0 : (subDockMouse.containsMouse ? 1.0 : 0.85)
                            scale: parent.isSelected ? 0.35 : (subDockMouse.containsMouse ? 1.10 : 1.0)
                            iconColor: modelData.active ? subWindow.theme.textPrimary : subWindow.theme.textSecondary
                            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.InOutQuad } }
                            Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.30 } }
                            Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        }

                        Text {
                            visible: subWindow.isWifi || subWindow.isBluetooth || subWindow.isSound || subWindow.isKeyboard || subWindow.isBattery || subWindow.isCalendar || subWindow.isClock || subWindow.isTrayMenu || subWindow.isNotifications
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.isSelected ? 26 : 25
                            text: modelData.label
                            color: parent.isSelected
                                ? subWindow.theme.accent
                                : (modelData.active ? subWindow.theme.textPrimary : subWindow.theme.textSecondary)
                            font.family: subWindow.theme.fontMono
                            font.pixelSize: 8
                            font.weight: (parent.isSelected || modelData.active) ? Font.Bold : Font.Medium
                            Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }

                        // Punto indicador de 4 px (firma de Nimbo)
                        Rectangle {
                            width: 4
                            height: 4
                            radius: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: (subWindow.isWifi || subWindow.isBluetooth || subWindow.isSound || subWindow.isKeyboard || subWindow.isBattery || subWindow.isCalendar || subWindow.isClock || subWindow.isTrayMenu || subWindow.isNotifications) ? 1 : 2
                            opacity: modelData.active ? 1.0 : 0.0
                            scale: modelData.active ? 1.0 : 0.3
                            color: subWindow.theme.accent
                            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                        }

                        MouseArea {
                            id: subDockMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: subWindow.hoveredDockIndex = index
                            onClicked: subWindow.triggerSubDockItem(modelData)
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                anchors.bottom: parent.bottom
                color: subWindow.theme.borderSubtle
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                subWindow.theme.activeOverlay = "none";
                event.accepted = true;
                return;
            }
            if (subWindow.calInputEditing || subWindow.pendingWifiSsid.length > 0) return;

            let actionTriggered = true;
            if (subWindow.isNotifications) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_V) {
                    const list = subWindow.filteredNotifications || [];
                    if (list.length > 0 && list[0]) {
                        subWindow.theme.activateNotification(list[0].id);
                    }
                    event.accepted = true;
                } else if (event.key === Qt.Key_D || event.key === Qt.Key_Backspace) {
                    const list = subWindow.filteredNotifications || [];
                    if (list.length > 0 && list[0]) {
                        subWindow.theme.dismissNotification(list[0].id);
                    }
                    event.accepted = true;
                } else if (event.key === Qt.Key_C) {
                    subWindow.theme.clearAllNotifications();
                    event.accepted = true;
                } else if (event.key === Qt.Key_M) {
                    subWindow.theme.toggleDnd();
                    event.accepted = true;
                } else if (event.key === Qt.Key_T) {
                    subWindow.theme.sendTestNotification();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Tab) {
                    const tabs = ["todas", "criticas", "apps", "config"];
                    subWindow.notifSubTab = tabs[(tabs.indexOf(subWindow.notifSubTab) + 1) % tabs.length];
                    event.accepted = true;
                } else {
                    actionTriggered = false;
                }
            } else if (subWindow.isSound) {
                if (event.key === Qt.Key_Left) {
                    subWindow.theme.stepVolume(-5);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Right) {
                    subWindow.theme.stepVolume(5);
                    event.accepted = true;
                } else if (event.key === Qt.Key_M) {
                    subWindow.theme.toggleMute();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Tab) {
                    const tabs = ["salida", "mezclador", "entrada", "estudio"];
                    subWindow.soundSubTab = tabs[(tabs.indexOf(subWindow.soundSubTab) + 1) % tabs.length];
                    event.accepted = true;
                } else {
                    actionTriggered = false;
                }
            } else if (subWindow.isWifi) {
                if (event.key === Qt.Key_Tab) {
                    const tabs = ["redes", "velocidad", "dns", "gaming"];
                    subWindow.wifiSubTab = tabs[(tabs.indexOf(subWindow.wifiSubTab) + 1) % tabs.length];
                    event.accepted = true;
                } else if (event.key === Qt.Key_R) {
                    subWindow.theme.refreshWifiNetworks();
                    event.accepted = true;
                } else {
                    actionTriggered = false;
                }
            } else if (subWindow.isBluetooth) {
                if (event.key === Qt.Key_Tab) {
                    const tabs = ["dispositivos", "audio", "adaptador"];
                    subWindow.btSubTab = tabs[(tabs.indexOf(subWindow.btSubTab) + 1) % tabs.length];
                    event.accepted = true;
                } else if (event.key === Qt.Key_R) {
                    subWindow.theme.refreshBluetoothDevices();
                    event.accepted = true;
                } else {
                    actionTriggered = false;
                }
            } else if (subWindow.isBattery) {
                if (event.key === Qt.Key_1) {
                    subWindow.theme.setPowerProfile("power-saver");
                    event.accepted = true;
                } else if (event.key === Qt.Key_2) {
                    subWindow.theme.setPowerProfile("balanced");
                    event.accepted = true;
                } else if (event.key === Qt.Key_3) {
                    subWindow.theme.setPowerProfile("performance");
                    event.accepted = true;
                } else if (event.key === Qt.Key_Tab) {
                    const tabs = ["nucleos", "termica", "procesos"];
                    subWindow.batSubTab = tabs[(tabs.indexOf(subWindow.batSubTab) + 1) % tabs.length];
                    event.accepted = true;
                } else if (event.key === Qt.Key_R) {
                    subWindow.theme.telemetryProc.running = true;
                    subWindow.theme.powerProfileProc.running = true;
                    event.accepted = true;
                } else {
                    actionTriggered = false;
                }
            } else if (subWindow.isKeyboard) {
                if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    subWindow.theme.switchKeyboardLayout();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Tab) {
                    const tabs = ["layouts", "cadencia", "touchpad"];
                    subWindow.kbSubTab = tabs[(tabs.indexOf(subWindow.kbSubTab) + 1) % tabs.length];
                    event.accepted = true;
                } else if (event.key === Qt.Key_Left && subWindow.kbSubTab === "cadencia") {
                    subWindow.theme.setHyprRepeatRate(Math.max(15, subWindow.theme.hyprKbRepeatRate - 5));
                    event.accepted = true;
                } else if (event.key === Qt.Key_Right && subWindow.kbSubTab === "cadencia") {
                    subWindow.theme.setHyprRepeatRate(Math.min(100, subWindow.theme.hyprKbRepeatRate + 5));
                    event.accepted = true;
                } else {
                    actionTriggered = false;
                }
            } else if (subWindow.isClock) {
                if (event.key === Qt.Key_Tab) {
                    const tabs = ["pronostico", "atmosfera", "mundial"];
                    subWindow.clockSubTab = tabs[(tabs.indexOf(subWindow.clockSubTab) + 1) % tabs.length];
                    event.accepted = true;
                } else if (event.key === Qt.Key_R) {
                    subWindow.theme.refreshWeather();
                    event.accepted = true;
                } else if (event.key === Qt.Key_T) {
                    subWindow.theme.clock24h = !subWindow.theme.clock24h;
                    event.accepted = true;
                } else {
                    actionTriggered = false;
                }
            } else {
                actionTriggered = false;
            }
            if (actionTriggered && subBgCanvas) {
                subBgCanvas.triggerImpulse("tab", 0.7);
            }
        }

        // =====================================================================
        // SUBVENTANAS CON CARGA DIFERIDA (`NimboLazyLoader`, 320 ms)
        // =====================================================================
        NimboLazyLoader {
            id: wifiSubLoader
            panelActive: subWindow.isWifi
            targetSource: "panels/WifiSubPanel.qml"
            initialProps: ({ theme: subWindow.theme, subWindow: subWindow })
            onLoaded: subWindow.scheduleFullRepaint()
        }

        NimboLazyLoader {
            id: btSubLoader
            panelActive: subWindow.isBluetooth
            targetSource: "panels/BluetoothSubPanel.qml"
            initialProps: ({ theme: subWindow.theme, subWindow: subWindow })
            onLoaded: subWindow.scheduleFullRepaint()
        }

        NimboLazyLoader {
            id: soundSubLoader
            panelActive: subWindow.isSound
            targetSource: "panels/SoundSubPanel.qml"
            initialProps: ({ theme: subWindow.theme, subWindow: subWindow })
            onLoaded: subWindow.scheduleFullRepaint()
        }

        NimboLazyLoader {
            id: kbSubLoader
            panelActive: subWindow.isKeyboard
            targetSource: "panels/KeyboardSubPanel.qml"
            initialProps: ({ theme: subWindow.theme, subWindow: subWindow })
            onLoaded: subWindow.scheduleFullRepaint()
        }

        NimboLazyLoader {
            id: batSubLoader
            panelActive: subWindow.isBattery
            targetSource: "panels/BatterySubPanel.qml"
            initialProps: ({ theme: subWindow.theme, subWindow: subWindow })
            onLoaded: subWindow.scheduleFullRepaint()
        }

        NimboLazyLoader {
            id: calSubLoader
            panelActive: subWindow.isCalendar
            targetSource: "panels/CalendarSubPanel.qml"
            initialProps: ({ theme: subWindow.theme, subWindow: subWindow })
            onLoaded: subWindow.scheduleFullRepaint()
        }

        NimboLazyLoader {
            id: clockSubLoader
            panelActive: subWindow.isClock
            targetSource: "panels/ClockSubPanel.qml"
            initialProps: ({ theme: subWindow.theme, subWindow: subWindow })
            onLoaded: subWindow.scheduleFullRepaint()
        }

        NimboLazyLoader {
            id: trayMenuSubLoader
            panelActive: subWindow.isTrayMenu
            targetSource: "panels/TrayMenuSubPanel.qml"
            initialProps: ({ theme: subWindow.theme, subWindow: subWindow })
            onLoaded: subWindow.scheduleFullRepaint()
        }

        NimboLazyLoader {
            id: notifSubLoader
            panelActive: subWindow.isNotifications
            targetSource: "panels/NotificationsSubPanel.qml"
            initialProps: ({ theme: subWindow.theme, subWindow: subWindow })
            onLoaded: subWindow.scheduleFullRepaint()
        }
    }
}
