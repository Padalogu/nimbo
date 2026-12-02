import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 5. RED WI-FI Y ETHERNET (`nmcli`), DNS, BENCHMARK Y VELOCIDAD REALES
    // =========================================================================
    property bool wifiEnabled: Networking.wifiEnabled !== undefined ? Networking.wifiEnabled : true
    property string currentWifiSsid: ""
    readonly property string wifiActiveSsid: currentWifiSsid
    property int wifiSignalPct: 0
    property string wifiChannel: "—"
    property int wifiChannelPeers: 1
    property string wifiFreqBand: "—"
    property string wifiLinkRate: "—"
    property string wifiSecurity: "WPA2"
    property string wifiLocalIp: "—"
    property string wifiGateway: "—"
    property string wifiMacAddr: ""
    property string wifiPublicIp: "—"
    property bool showPublicIp: false
    property string wifiIspOrg: "Detectando proveedor..."
    property string vpnStatusLabel: "Sin VPN activa"
    property var vpnProfilesList: []
    property bool vpnActionBusy: false
    property bool hotspotActive: false
    property string hotspotSsid: "Nimbo-AP"
    property string hotspotConnName: ""
    property bool hotspotActionBusy: false
    property string wifiSavedPsk: ""
    property bool showSavedPsk: false
    property string wifiActionFeedback: ""

    // Estado e información en vivo de interfaz cableada Ethernet (ej. eno1 / enp*)
    property bool ethernetConnected: false
    property string ethernetDevice: "eno1"
    property string ethernetConnName: "Conexión cableada"
    property string ethernetSpeed: "1000 Mbit/s"
    property string ethernetDuplex: "Full Duplex"
    property string ethernetLocalIp: "—"
    property string ethernetGateway: "—"
    property string ethernetMacAddr: "—"
    property string ethernetDns: "—"

    // Smart Wi-Fi: desactiva el radio Wi-Fi cuando hay Ethernet activo y lo restaura automáticamente si el cable se desconecta
    property bool smartWifiAutoSwitch: false
    property bool wifiDisabledBySmartEth: false
    onSmartWifiAutoSwitchChanged: { if (theme) theme.scheduleSaveConfig(); }

    onEthernetConnectedChanged: {
        if (!smartWifiAutoSwitch) return;
        if (ethernetConnected) {
            if (wifiEnabled) {
                wifiDisabledBySmartEth = true;
                wifiEnabled = false;
                Quickshell.execDetached(["nmcli", "radio", "wifi", "off"]);
                showWifiFeedback("Smart Wi-Fi: Wi-Fi pausado (Usando solo Ethernet)");
            }
        } else {
            if (!wifiEnabled || wifiDisabledBySmartEth) {
                wifiDisabledBySmartEth = false;
                wifiEnabled = true;
                Quickshell.execDetached(["nmcli", "radio", "wifi", "on"]);
                showWifiFeedback("Smart Wi-Fi: Ethernet desconectado, restaurando Wi-Fi...");
                wifiPostChangeTimer.restart();
            }
        }
    }

    readonly property string networkIconName: ethernetConnected ? "ethernet" : "wifi"

    readonly property string maskedPublicIp: {
        if (!wifiPublicIp || wifiPublicIp === "—") return "—";
        if (showPublicIp) return wifiPublicIp;
        const parts = wifiPublicIp.split(".");
        if (parts.length === 4) return "•••.•••." + parts[2] + "." + parts[3];
        return "••••••••••••";
    }

    readonly property string wifiChannelSummary: {
        const estado = wifiChannelPeers <= 2 ? "Canal limpio" : "Canal concurrido";
        return "Canal " + wifiChannel + " · " + estado + " (" + wifiChannelPeers + (wifiChannelPeers === 1 ? " red)" : " redes)");
    }

    property string wifiActiveDns: "—"
    property string wifiDnsPreset: "auto" // "auto" | "cloudflare" | "google" | "quad9" | "adguard" | "custom"
    onWifiDnsPresetChanged: { if (theme) theme.scheduleSaveConfig(); }

    readonly property string wifiSignalQualityLabel: {
        if (!wifiEnabled) return "Apagado";
        if (wifiSignalPct >= 67) return "Buena";
        if (wifiSignalPct >= 38) return "Intermedia";
        return "Débil";
    }

    // Barras de señal Wi-Fi estilo teléfono: 3 = Buena, 2 = Intermedia, 1 = Débil, 0 = Apagado/Sin red
    readonly property int wifiSignalBars: {
        if (!wifiEnabled || !currentWifiSsid || currentWifiSsid.length === 0) return 0;
        if (wifiSignalPct >= 67) return 3;
        if (wifiSignalPct >= 38) return 2;
        return 1;
    }

    readonly property string wifiDnsLabel: {
        if (wifiDnsPreset === "cloudflare" || wifiActiveDns.indexOf("1.1.1.1") !== -1) return "Cloudflare · " + wifiActiveDns;
        if (wifiDnsPreset === "google" || wifiActiveDns.indexOf("8.8.8.8") !== -1) return "Google DNS · " + wifiActiveDns;
        if (wifiDnsPreset === "quad9" || wifiActiveDns.indexOf("9.9.9.9") !== -1) return "Quad9 · " + wifiActiveDns;
        if (wifiDnsPreset === "adguard" || wifiActiveDns.indexOf("94.140.14.14") !== -1) return "AdGuard · " + wifiActiveDns;
        if (wifiDnsPreset === "custom") return "Personalizado · " + wifiActiveDns;
        return "Auto (Router) · " + wifiActiveDns;
    }

    property string internetState: "full" // "full" | "limited" | "portal" | "none"
    readonly property string internetStateLabel: {
        if (ethernetConnected && internetState === "full") return "Ethernet (" + ethernetDevice + ") · Conectividad completa";
        if (ethernetConnected && internetState === "limited") return "Ethernet (" + ethernetDevice + ") · Solo red local";
        if (!wifiEnabled && !ethernetConnected) return "Radio Wi-Fi apagado";
        if (internetState === "full") return "Conectividad completa a Internet";
        if (internetState === "portal") return "Portal cautivo detectado";
        if (internetState === "limited") return "Solo red local (sin salida)";
        return "Sin conexión";
    }

    // Diagnóstico de latencia y velocidad real (Cloudflare Speedtest)
    property bool wifiTesting: false
    property string pingGatewayMs: "—"
    property string pingInternetMs: "—"
    property string dnsResolveStatus: "—"
    property bool pingGatewayOk: true
    property bool pingInternetOk: true
    property bool dnsResolveOk: true

    property bool speedTesting: false
    property string speedDownMbps: "—"
    property string speedJitterMs: "—"
    property string speedPacketLoss: "0%"

    // Optimizador de Ping y Baja Latencia para Gaming (QoS DSCP CS4/EF + Kernel Busy-Poll + Anti-Bufferbloat + BSSID Lock)
    property bool gamingPingMode: false
    property bool gamingWmmDscpQos: true
    property bool gamingTcpBusyPoll: true
    property bool gamingLockBssid: true
    property bool gamingWifiNoPowerSave: true
    property bool gamingPingTesting: false
    property string gamingPingAvgMs: "—"
    property string gamingPingMinMaxMs: "—"
    property string gamingPingJitterMs: "—"
    property string gamingPingLossPct: "0%"
    readonly property string gamingQosStatusLabel: {
        if (!gamingPingMode) return "Estándar (Desactivado)";
        const mods = [];
        if (gamingWmmDscpQos) mods.push("QoS DSCP CS4");
        if (gamingTcpBusyPoll) mods.push("Low-Lat TCP + Queue 250");
        if (gamingLockBssid) mods.push("Anti-Roaming BSSID");
        if (gamingWifiNoPowerSave) mods.push("0 PowerSave");
        return mods.length > 0 ? ("Activo · " + mods.join(" · ")) : "Activo";
    }
    onGamingPingModeChanged: { if (theme) theme.scheduleSaveConfig(); }
    onGamingWmmDscpQosChanged: { if (theme) theme.scheduleSaveConfig(); }
    onGamingTcpBusyPollChanged: { if (theme) theme.scheduleSaveConfig(); }
    onGamingLockBssidChanged: { if (theme) theme.scheduleSaveConfig(); }
    onGamingWifiNoPowerSaveChanged: { if (theme) theme.scheduleSaveConfig(); }

    // Benchmark de proveedores DNS en vivo
    property bool dnsBenchmarking: false
    property string dnsFastestId: ""
    property var dnsBenchMs: ({
        "auto": "—",
        "cloudflare": "—",
        "google": "—",
        "quad9": "—",
        "adguard": "—"
    })

    // Historial en tiempo real de tráfico (24 muestras) para gráfica Canvas
    property real netRxKibs: 0.0
    property real netTxKibs: 0.0
    property real netPeakKibs: 64.0
    property var netRxHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property var netTxHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

    property bool wifiShowingScanResults: false
    property bool wifiScanningNow: false
    property var wifiNetworks: []
    property string wifiScannedCatalogStr: ""

    readonly property var wifiFullCatalog: {
        const out = [];
        const seen = ({});
        const live = wifiNetworks || [];
        for (let i = 0; i < live.length; i++) {
            const n = live[i];
            if (n && n.ssid) {
                seen[n.ssid] = true;
                out.push(n);
            }
        }
        const raw = (wifiScannedCatalogStr || "").trim();
        if (raw.length > 0) {
            const chunks = raw.split(";;");
            for (let j = 0; j < chunks.length; j++) {
                const parts = chunks[j].split("|");
                if (parts.length >= 5 && parts[0].trim().length > 0) {
                    const ssid = parts[0].trim();
                    if (!seen[ssid]) {
                        seen[ssid] = true;
                        const chanStr = String(parts[2] || "").replace(/^CH/i, "") || "—";
                        const sigNum = parseInt(String(parts[3] || "0").replace("%", ""), 10) || 0;
                        out.push({
                            inUse: ssid === currentWifiSsid,
                            active: ssid === currentWifiSsid,
                            saved: false,
                            fromConfig: true,
                            ssid: ssid,
                            band: parts[1] || "Wi-Fi",
                            chan: chanStr,
                            rate: "Anotada en sesión",
                            signal: sigNum,
                            security: parts[4] || "WPA2"
                        });
                    }
                }
            }
        }
        return out;
    }

    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btAvailable: btAdapter !== null
    property bool _fallbackBtEnabled: true
    readonly property bool btEnabled: btAdapter ? Boolean(btAdapter.enabled) : _fallbackBtEnabled
    readonly property bool btPowered: btEnabled

    // =========================================================================
    // 5B. CENTRO BLUETOOTH COMPLETO (Reactivo C++ vía Quickshell.Bluetooth + PipeWire)
    // =========================================================================
    property string _fallbackBtControllerName: "Nimbo Host"
    readonly property string btControllerName: (btAdapter && btAdapter.name) ? String(btAdapter.name) : _fallbackBtControllerName
    property string btControllerMac: ""
    property string btControllerVer: "Bluetooth 5.2 (HCI 0x0b)"
    property string btControllerRoles: "Central + Periférico · LE 1M/2M/Coded"
    property bool _fallbackBtDiscoverable: false
    readonly property bool btDiscoverable: btAdapter ? Boolean(btAdapter.discoverable) : _fallbackBtDiscoverable
    property bool _fallbackBtPairable: true
    readonly property bool btPairable: btAdapter ? Boolean(btAdapter.pairable) : _fallbackBtPairable
    property bool btShowingScanResults: false
    property bool _fallbackBtScanning: false
    readonly property bool btScanningNow: btAdapter ? Boolean(btAdapter.discovering) : _fallbackBtScanning
    property string btActionFeedback: ""
    property string btAudioProfile: "a2dp-sink" // "a2dp-sink" | "headset-head-unit" | "off"
    property string btAudioCodec: "AAC / SBC-XQ (Estéreo 48 kHz)"
    property int btLatencyOffsetMs: 0
    onBtAudioProfileChanged: { if (theme) theme.scheduleSaveConfig(); }
    onBtLatencyOffsetMsChanged: { if (theme) theme.scheduleSaveConfig(); }

    property var _fallbackBtDevices: []

    readonly property var btDevices: {
        if (!btAdapter) return _fallbackBtDevices || [];
        const raw = (btAdapter.devices && btAdapter.devices.values)
            ? btAdapter.devices.values
            : ((Bluetooth.devices && Bluetooth.devices.values) ? Bluetooth.devices.values : []);
        const showScan = btShowingScanResults;
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i];
            if (!d) continue;
            const mac = String(d.address || "").trim();
            if (!mac) continue;
            const conn = Boolean(d.connected);
            const pair = Boolean(d.paired || d.bonded);
            const trust = Boolean(d.trusted);
            if (!showScan && !pair && !conn && !trust) continue;
            const dispName = String(d.name || d.deviceName || "").trim();
            if (showScan && !pair && !conn && (!dispName || dispName === mac || dispName === mac.replace(/:/g, "-"))) continue;
            const name = dispName || mac;
            const rawIcon = String(d.icon || "").toLowerCase();
            let bat = -1;
            if (d.batteryAvailable && !isNaN(d.battery) && d.battery >= 0) {
                bat = d.battery <= 1.0 ? Math.round(d.battery * 100) : Math.round(d.battery);
            }
            let iconName = "bluetooth";
            let cat = "Periférico Bluetooth";
            let trans = "BlueZ · Estándar";
            if (rawIcon.indexOf("audio") !== -1 || rawIcon.indexOf("headset") !== -1 || rawIcon.indexOf("headphones") !== -1 || name.toLowerCase().indexOf("buds") !== -1) {
                iconName = "headphones";
                cat = "Audio · Auriculares";
                trans = "BlueZ · A2DP / HFP";
            } else if (rawIcon.indexOf("gaming") !== -1 || rawIcon.indexOf("joypad") !== -1 || name.toLowerCase().indexOf("controller") !== -1 || name.toLowerCase().indexOf("xbox") !== -1) {
                iconName = "gamepad";
                cat = "Gaming · Mando";
                trans = "BlueZ · HID Baja Latencia";
            } else if (rawIcon.indexOf("keyboard") !== -1 || rawIcon.indexOf("input") !== -1 || rawIcon.indexOf("mouse") !== -1) {
                iconName = "keyboard";
                cat = "Entrada · Teclado/Ratón";
                trans = "BlueZ · HID";
            }
            out.push({
                mac: mac,
                name: name,
                icon: iconName,
                category: cat,
                transport: trans,
                connected: conn,
                paired: pair,
                trusted: trust,
                battery: bat
            });
        }
        out.sort((a, b) => {
            if (a.connected && !b.connected) return -1;
            if (!a.connected && b.connected) return 1;
            if (a.trusted && !b.trusted) return -1;
            if (!a.trusted && b.trusted) return 1;
            return a.name.localeCompare(b.name);
        });
        return out;
    }

    readonly property var btHeroDevice: {
        if (!btDevices || btDevices.length === 0) return null;
        for (let i = 0; i < btDevices.length; i++) {
            if (btDevices[i].connected) return btDevices[i];
        }
        return btDevices[0];
    }

    readonly property int btConnectedCount: {
        if (!btEnabled) return 0;
        let count = 0;
        const list = btDevices || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected) count++;
        }
        return count;
    }

    readonly property string btIconName: (btEnabled && btConnectedCount > 0) ? "bluetooth-connected" : "bluetooth"

    readonly property string btSubtitle: {
        if (!btEnabled) return "Desactivado";
        const list = btDevices || [];
        let firstConn = "";
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected) {
                firstConn = list[i].name;
                break;
            }
        }
        if (btConnectedCount > 1) return btConnectedCount + " conectados · " + firstConn;
        if (btConnectedCount === 1) return firstConn + " conectado";
        return list.length + (list.length === 1 ? " vinculado" : " vinculados");
    }

    function showBtFeedback(msg) {
        btActionFeedback = msg;
        btFeedbackClearTimer.restart();
    }

    property var btFeedbackClearTimer: Timer {
        interval: 2800
        repeat: false
        onTriggered: svc.btActionFeedback = ""
    }

    property var btPostActionTimer: Timer {
        interval: 950
        repeat: false
        onTriggered: svc.refreshBluetoothDevices()
    }

    property var btScanStopTimer: Timer {
        interval: 5000
        repeat: false
        onTriggered: {
            if (svc.btAdapter && svc.btAdapter.discovering) {
                svc.btAdapter.discovering = false;
            }
            svc.showBtFeedback("Escaneo Bluetooth finalizado");
        }
    }

    property var btMacResolveProc: Process {
        running: false
        command: [
            "busctl", "--system", "get-property", "org.bluez",
            (svc.btAdapter && svc.btAdapter.dbusPath) ? String(svc.btAdapter.dbusPath) : "/org/bluez/hci0",
            "org.bluez.Adapter1", "Address"
        ]
        stdout: SplitParser {
            onRead: line => {
                const m = String(line || "").match(/"([0-9A-Fa-f:]{17})"/);
                if (m && m[1]) svc.btControllerMac = m[1].toUpperCase();
            }
        }
    }

    function showWifiFeedback(msg) {
        wifiActionFeedback = msg;
        wifiFeedbackClearTimer.restart();
    }

    property var wifiFeedbackClearTimer: Timer {
        interval: 2800
        repeat: false
        onTriggered: svc.wifiActionFeedback = ""
    }

    function toggleWifi() {
        wifiEnabled = !wifiEnabled;
        if (wifiEnabled && smartWifiAutoSwitch && ethernetConnected) {
            // Si el usuario enciende Wi-Fi manualmente mientras hay Ethernet, desactiva el bloqueo temporal
            wifiDisabledBySmartEth = false;
        }
        Quickshell.execDetached(["nmcli", "radio", "wifi", wifiEnabled ? "on" : "off"]);
    }

    function toggleSmartWifi() {
        smartWifiAutoSwitch = !smartWifiAutoSwitch;
        if (smartWifiAutoSwitch) {
            if (ethernetConnected && wifiEnabled) {
                wifiDisabledBySmartEth = true;
                wifiEnabled = false;
                Quickshell.execDetached(["nmcli", "radio", "wifi", "off"]);
                showWifiFeedback("Smart Wi-Fi activado: usando solo Ethernet (Wi-Fi volverá al desconectar cable)");
            } else {
                showWifiFeedback("Smart Wi-Fi activado: priorizará Ethernet automáticamente");
            }
        } else {
            if (!wifiEnabled || wifiDisabledBySmartEth) {
                wifiDisabledBySmartEth = false;
                wifiEnabled = true;
                Quickshell.execDetached(["nmcli", "radio", "wifi", "on"]);
                wifiPostChangeTimer.restart();
            }
            showWifiFeedback("Smart Wi-Fi desactivado: Wi-Fi encendido");
        }
    }

    // Por defecto: solo lee las redes guardadas en disco y el enlace activo del kernel (0 escaneos de radio)
    function refreshWifiNetworks() {
        wifiShowingScanResults = false;
        wifiSavedProc.running = true;
        wifiInfoProc.running = true;
    }

    // Solo escanea el aire 1 vez cuando el usuario pulsa explícitamente el botón "Escanear"
    function rescanWifi() {
        if (wifiScanningNow) return;
        wifiShowingScanResults = true;
        wifiScanningNow = true;
        showWifiFeedback("Escaneando redes cercanas (1 sola vez)...");
        wifiScanProc.running = true;
    }

    function connectWifi(ssid, password) {
        if (!ssid) return;
        showWifiFeedback("Conectando a " + ssid + "...");
        if (password && password.trim().length > 0) {
            Quickshell.execDetached(["nmcli", "device", "wifi", "connect", ssid, "password", password.trim()]);
        } else {
            Quickshell.execDetached(["nmcli", "device", "wifi", "connect", ssid]);
        }
        currentWifiSsid = ssid;
        wifiPostChangeTimer.restart();
    }

    property string wifiDevice: "wlan0"

    function disconnectWifi() {
        const dev = wifiDevice || "wlan0";
        showWifiFeedback("Desconectando " + dev + "...");
        Quickshell.execDetached([
            "sh", "-c",
            "WDEV=\"$1\"; if [ -z \"$WDEV\" ] || [ ! -e \"/sys/class/net/$WDEV\" ]; then WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); fi; nmcli device disconnect \"${WDEV:-wlan0}\"",
            "--",
            dev
        ]);
        wifiPostChangeTimer.restart();
    }

    function forgetWifi(ssid) {
        const target = ssid || currentWifiSsid;
        if (!target) return;
        showWifiFeedback("Perfil olvidado: " + target);
        Quickshell.execDetached(["nmcli", "connection", "delete", target]);
        wifiPostChangeTimer.restart();
    }

    function copyCurrentWifiPassword() {
        if (wifiSavedPsk && wifiSavedPsk.length > 0) {
            Quickshell.execDetached([
                "sh", "-c",
                "if ! printf '%s' \"$1\" | wl-copy --sensitive --type text/plain 2>/dev/null; then " +
                "  printf '%s' \"$1\" | wl-copy --type text/plain 2>/dev/null && " +
                "  (sleep 0.5 && cliphist list 2>/dev/null | head -n1 | cliphist delete >/dev/null 2>&1) & " +
                "fi",
                "sh",
                wifiSavedPsk
            ]);
            showWifiFeedback("Contraseña Wi-Fi copiada (protegida contra historial)");
        } else {
            showWifiFeedback("Sin clave WPA guardada para esta red");
        }
    }

    function copyWifiQrString() {
        const qr = "WIFI:S:" + currentWifiSsid + ";T:WPA;P:" + (wifiSavedPsk || "") + ";;";
        Quickshell.execDetached([
            "sh", "-c",
            "if ! printf '%s' \"$1\" | wl-copy --sensitive --type text/plain 2>/dev/null; then " +
            "  printf '%s' \"$1\" | wl-copy --type text/plain 2>/dev/null && " +
            "  (sleep 0.5 && cliphist list 2>/dev/null | head -n1 | cliphist delete >/dev/null 2>&1) & " +
            "fi",
            "sh",
            qr
        ]);
        showWifiFeedback("Cadena QR Wi-Fi copiada (protegida contra historial)");
    }

    function copyPublicIp() {
        if (wifiPublicIp && wifiPublicIp !== "—") {
            Quickshell.execDetached(["wl-copy", wifiPublicIp]);
            showWifiFeedback("IP pública copiada al portapapeles");
        }
    }

    function copyEthernetIp() {
        if (ethernetLocalIp && ethernetLocalIp !== "—") {
            Quickshell.execDetached(["wl-copy", ethernetLocalIp]);
            showWifiFeedback("IPv4 Ethernet copiada: " + ethernetLocalIp);
        }
    }

    function copyEthernetMac() {
        if (ethernetMacAddr && ethernetMacAddr !== "—") {
            Quickshell.execDetached(["wl-copy", ethernetMacAddr]);
            showWifiFeedback("MAC Ethernet copiada: " + ethernetMacAddr);
        }
    }

    function toggleEthernetConnection() {
        const dev = ethernetDevice || "eno1";
        if (ethernetConnected) {
            showWifiFeedback("Desconectando Ethernet (" + dev + ")...");
            Quickshell.execDetached(["nmcli", "device", "disconnect", dev]);
        } else {
            showWifiFeedback("Conectando Ethernet (" + dev + ")...");
            Quickshell.execDetached(["nmcli", "device", "connect", dev]);
        }
        wifiPostChangeTimer.restart();
    }

    property var vpnToggleProc: Process {
        property string targetName: ""
        property bool wasActive: false
        running: false
        onExited: (exitCode, exitStatus) => {
            svc.vpnActionBusy = false;
            if (exitCode === 0) {
                svc.showWifiFeedback((svc.vpnToggleProc.wasActive ? "VPN desconectada: " : "VPN conectada: ") + svc.vpnToggleProc.targetName);
            } else {
                svc.showWifiFeedback("Error al cambiar estado VPN: " + svc.vpnToggleProc.targetName);
            }
            svc.wifiInfoProc.running = false;
            svc.wifiInfoProc.running = true;
        }
    }

    function toggleVpnProfile(name) {
        if (vpnActionBusy) return;
        const cleanName = String(name || "").trim();
        if (!cleanName) return;
        let currentlyActive = false;
        const list = vpnProfilesList || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === cleanName && list[i].active) {
                currentlyActive = true;
                break;
            }
        }
        vpnActionBusy = true;
        vpnToggleProc.running = false;
        vpnToggleProc.targetName = cleanName;
        vpnToggleProc.wasActive = currentlyActive;
        showWifiFeedback((currentlyActive ? "Desconectando VPN " : "Conectando VPN ") + cleanName + "...");
        vpnToggleProc.command = [
            "sh", "-c",
            "NAME=\"$1\"; MODE=\"$2\"; " +
            "if nmcli -g connection.id connection show \"$NAME\" >/dev/null 2>&1; then " +
            "  if nmcli -t -f NAME connection show --active 2>/dev/null | grep -Fxq \"$NAME\"; then " +
            "    nmcli connection down \"$NAME\"; " +
            "  else " +
            "    nmcli connection up \"$NAME\"; " +
            "  fi; " +
            "elif [ \"$NAME\" = \"Tailscale\" ] && command -v tailscale >/dev/null 2>&1; then " +
            "  if [ \"$MODE\" = \"down\" ] || ip -4 addr show tailscale0 >/dev/null 2>&1; then " +
            "    tailscale down; " +
            "  else " +
            "    tailscale up; " +
            "  fi; " +
            "else exit 1; fi",
            "sh",
            cleanName,
            currentlyActive ? "down" : "up",
            ""
        ];
        vpnToggleProc.running = true;
    }

    property var hotspotToggleProc: Process {
        property bool turningOff: false
        property string targetSsid: "Nimbo-AP"
        running: false
        onExited: (exitCode, exitStatus) => {
            svc.hotspotActionBusy = false;
            if (exitCode === 0) {
                svc.hotspotActive = !svc.hotspotToggleProc.turningOff;
                svc.showWifiFeedback(svc.hotspotToggleProc.turningOff
                    ? "Hotspot Wi-Fi detenido"
                    : ("Hotspot activo: " + svc.hotspotToggleProc.targetSsid));
            } else {
                svc.showWifiFeedback(svc.hotspotToggleProc.turningOff
                    ? "Error al detener Hotspot Wi-Fi"
                    : "Error al iniciar Hotspot Wi-Fi");
            }
            svc.wifiInfoProc.running = false;
            svc.wifiInfoProc.running = true;
        }
    }

    function toggleWifiHotspot(ssidInput, passInput) {
        if (hotspotActionBusy) return;
        const turningOff = Boolean(hotspotActive);
        const targetSsid = String(ssidInput || hotspotSsid || "Nimbo-AP").trim() || "Nimbo-AP";
        const targetPass = String(passInput || "").trim();
        if (!turningOff && targetPass.length > 0 && targetPass.length < 8) {
            showWifiFeedback("La contraseña del Hotspot requiere al menos 8 caracteres");
            return;
        }
        const targetConnOrDev = turningOff
            ? (String(hotspotConnName || "").trim() || "Hotspot")
            : (String(wifiDevice || "").trim() || "wlan0");

        if (!turningOff) {
            hotspotSsid = targetSsid;
        }
        hotspotActionBusy = true;
        hotspotToggleProc.running = false;
        hotspotToggleProc.turningOff = turningOff;
        hotspotToggleProc.targetSsid = targetSsid;
        showWifiFeedback(turningOff ? "Deteniendo Hotspot Wi-Fi..." : ("Iniciando Hotspot " + targetSsid + "..."));

        const script = turningOff
            ? ("CONN=\"$3\"; " +
               "if [ -n \"$CONN\" ] && nmcli connection down \"$CONN\" >/dev/null 2>&1; then exit 0; fi; " +
               "FOUND=$(nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | while IFS=: read -r N T; do " +
               "  [ \"$T\" = \"802-11-wireless\" ] || continue; " +
               "  M=$(nmcli -g 802-11-wireless.mode connection show \"$N\" 2>/dev/null || true); " +
               "  if [ \"$M\" = \"ap\" ] || [ \"$N\" = \"Hotspot\" ]; then printf '%s' \"$N\"; break; fi; " +
               "done); " +
               "if [ -n \"$FOUND\" ]; then nmcli connection down \"$FOUND\"; else nmcli connection down Hotspot; fi")
            : ("WDEV=\"$3\"; " +
               "if [ -z \"$WDEV\" ] || [ ! -e \"/sys/class/net/$WDEV\" ]; then WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); fi; " +
               "WDEV=${WDEV:-wlan0}; " +
               "if [ -n \"$2\" ]; then nmcli device wifi hotspot ifname \"$WDEV\" con-name Hotspot ssid \"$1\" password \"$2\"; " +
               "else nmcli device wifi hotspot ifname \"$WDEV\" con-name Hotspot ssid \"$1\"; fi");

        hotspotToggleProc.command = [
            "sh", "-c",
            script,
            "sh",
            targetSsid,
            targetPass,
            targetConnOrDev
        ];
        hotspotToggleProc.running = true;
    }

    function setDnsPreset(preset) {
        wifiDnsPreset = preset;
        const conn = (ethernetConnected && (!wifiEnabled || !currentWifiSsid)) ? ethernetConnName : currentWifiSsid;
        if (!conn) return;
        let dnsServers = "";
        let ignoreAuto = "yes";
        if (preset === "cloudflare") {
            wifiActiveDns = "1.1.1.1, 1.0.0.1";
            dnsServers = "1.1.1.1 1.0.0.1";
        } else if (preset === "google") {
            wifiActiveDns = "8.8.8.8, 8.8.4.4";
            dnsServers = "8.8.8.8 8.8.4.4";
        } else if (preset === "quad9") {
            wifiActiveDns = "9.9.9.9, 149.112.112.112";
            dnsServers = "9.9.9.9 149.112.112.112";
        } else if (preset === "adguard") {
            wifiActiveDns = "94.140.14.14, 94.140.15.15";
            dnsServers = "94.140.14.14 94.140.15.15";
        } else {
            ignoreAuto = "no";
            dnsServers = "";
        }
        showWifiFeedback("DNS actualizado: " + preset.toUpperCase());
        Quickshell.execDetached([
            "sh", "-c",
            "nmcli connection modify \"$1\" ipv4.ignore-auto-dns \"$2\" ipv4.dns \"$3\" && nmcli connection up \"$1\"",
            "--",
            conn,
            ignoreAuto,
            dnsServers
        ]);
        wifiPostChangeTimer.restart();
    }

    function setCustomDns(customIpStr) {
        const clean = (customIpStr || "").trim().replace(/,/g, " ");
        if (!clean) return;
        const conn = (ethernetConnected && (!wifiEnabled || !currentWifiSsid)) ? ethernetConnName : currentWifiSsid;
        if (!conn) return;
        wifiDnsPreset = "custom";
        wifiActiveDns = clean.replace(/\s+/g, ", ");
        showWifiFeedback("DNS personalizado aplicado: " + wifiActiveDns);
        Quickshell.execDetached([
            "sh", "-c",
            "nmcli connection modify \"$1\" ipv4.ignore-auto-dns yes ipv4.dns \"$2\" && nmcli connection up \"$1\"",
            "--",
            conn,
            clean
        ]);
        wifiPostChangeTimer.restart();
    }

    function flushDnsCache() {
        Quickshell.execDetached(["sh", "-c", "resolvectl flush-caches 2>/dev/null || true"]);
        showWifiFeedback("Caché DNS del sistema vaciada");
    }

    function verifyInternet() {
        if (wifiTesting) return;
        wifiTesting = true;
        netVerifyProc.running = true;
        if (wifiPublicIp === "—") publicIpProc.running = true;
    }

    function runSpeedTest() {
        if (speedTesting) return;
        speedTesting = true;
        showWifiFeedback("Midiendo velocidad de descarga y jitter...");
        speedTestProc.running = true;
    }

    function runDnsBenchmark() {
        if (dnsBenchmarking) return;
        dnsBenchmarking = true;
        showWifiFeedback("Comparando latencia de 5 servidores DNS...");
        dnsBenchProc.running = true;
    }

    property var wifiPostChangeTimer: Timer {
        interval: 1800
        repeat: false
        onTriggered: {
            svc.refreshWifiNetworks();
            svc.verifyInternet();
        }
    }

    property var publicIpProc: Process {
        command: ["sh", "-c", "curl -s --max-time 3 https://ipinfo.io/json | jq -c '{ip, org, city}'"]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.ip) svc.wifiPublicIp = obj.ip;
                    if (obj.org) {
                        const cleanOrg = obj.org.replace(/^AS\d+\s+/, "");
                        svc.wifiIspOrg = cleanOrg + (obj.city ? (" · " + obj.city) : "");
                    }
                } catch (e) {}
            }
        }
    }

    property var speedTestProc: Process {
        command: [
            "sh", "-c",
            "BPS=$(curl -s -w '%{speed_download}' -o /dev/null --max-time 5 'https://speed.cloudflare.com/__down?bytes=4000000' 2>/dev/null || echo 0); " +
            "PING_OUT=$(ping -c 4 -i 0.2 -W 1 1.1.1.1 2>/dev/null); " +
            "LOSS=$(echo \"$PING_OUT\" | grep -o '[0-9.]*% packet loss' | cut -d' ' -f1); " +
            "JITTER=$(echo \"$PING_OUT\" | awk -F'/' 'END{if($7!=\"\") printf \"%.1f ms\", $7; else print \"0.0 ms\"}'); " +
            "printf '{\"bps\":%s,\"loss\":\"%s\",\"jitter\":\"%s\"}\\n' \"${BPS:-0}\" \"${LOSS:-0%}\" \"$JITTER\""
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.bps && obj.bps > 0) {
                        const mbps = (obj.bps * 8.0) / 1000000.0;
                        svc.speedDownMbps = mbps.toFixed(1).replace(".", ",") + " Mbps";
                    } else {
                        svc.speedDownMbps = "Sin respuesta";
                    }
                    if (obj.loss) svc.speedPacketLoss = obj.loss;
                    if (obj.jitter) svc.speedJitterMs = obj.jitter.replace(".", ",");
                    svc.showWifiFeedback("Test completado: " + svc.speedDownMbps);
                } catch (e) {}
                svc.speedTesting = false;
            }
        }
    }

    // Ráfaga de 10 paquetes ICMP de alta frecuencia (100 ms intervalo) para medir Ping promedio, Mín/Máx, Jitter y Pérdida en Gaming
    property var gamingPingBurstProc: Process {
        command: [
            "sh", "-c",
            "PING_OUT=$(ping -c 10 -i 0.12 -W 1 1.1.1.1 2>/dev/null); " +
            "LOSS=$(echo \"$PING_OUT\" | grep -o '[0-9.]*% packet loss' | cut -d' ' -f1); " +
            "STATS=$(echo \"$PING_OUT\" | awk -F'/' 'END{if($5!=\"\") printf \"%.1f|%.1f / %.1f|%.2f\", $5, $4, $6, $7; else print \"Fallo|—|—\"}'); " +
            "AVG=$(echo \"$STATS\" | cut -d'|' -f1); " +
            "MINMAX=$(echo \"$STATS\" | cut -d'|' -f2); " +
            "JIT=$(echo \"$STATS\" | cut -d'|' -f3); " +
            "printf '{\"avg\":\"%s\",\"minmax\":\"%s\",\"jitter\":\"%s\",\"loss\":\"%s\"}\\n' \"$AVG\" \"$MINMAX\" \"$JIT\" \"${LOSS:-0%}\""
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.avg && obj.avg !== "Fallo") {
                        svc.gamingPingAvgMs = obj.avg.replace(".", ",") + " ms";
                        svc.pingInternetMs = svc.gamingPingAvgMs;
                        svc.pingInternetOk = true;
                    } else {
                        svc.gamingPingAvgMs = "Fallo";
                    }
                    if (obj.minmax && obj.minmax !== "—") {
                        svc.gamingPingMinMaxMs = obj.minmax.replace(/\./g, ",") + " ms";
                    }
                    if (obj.jitter && obj.jitter !== "—") {
                        svc.gamingPingJitterMs = obj.jitter.replace(".", ",") + " ms";
                        svc.speedJitterMs = svc.gamingPingJitterMs;
                    }
                    if (obj.loss) {
                        svc.gamingPingLossPct = obj.loss;
                        svc.speedPacketLoss = obj.loss;
                    }
                    svc.showWifiFeedback("Ping Gaming: " + svc.gamingPingAvgMs + " · Jitter " + svc.gamingPingJitterMs);
                } catch (e) {}
                svc.gamingPingTesting = false;
            }
        }
    }

    property var gamingPingApplyProc: Process {
        property bool silentRun: false
        property bool targetActive: false
        running: false
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                const warnMsg = "⚠️ Permisos insuficientes (sudo -n falló): ajustes de kernel/QoS Gaming no aplicados";
                svc.showWifiFeedback(warnMsg);
                if (svc.theme) svc.theme.showHyprFeedback(warnMsg);
                Quickshell.execDetached([
                    "sh", "-c",
                    "notify-send -u normal -a 'Nimbo Shell' 'Modo Gaming: Permisos requeridos' 'sudo -n falló; no se pudieron aplicar los ajustes privilegiados de red.' 2>/dev/null || true"
                ]);
                return;
            }
            if (!svc.gamingPingApplyProc.silentRun) {
                const act = svc.gamingPingApplyProc.targetActive;
                svc.showWifiFeedback(act
                    ? "⚡ Modo Gaming Low-Ping activado (" + svc.gamingQosStatusLabel + ")"
                    : "Modo Gaming Low-Ping desactivado (valores estándar restaurados)");
                if (svc.theme) {
                    svc.theme.showHyprFeedback(act
                        ? "⚡ Modo Gaming Low-Ping activado (" + svc.gamingQosStatusLabel + ")"
                        : "Modo Gaming Low-Ping desactivado");
                }
            }
        }
    }

    function applyGamingPingStack(silent) {
        const active = gamingPingMode;
        const useQos = active && gamingWmmDscpQos;
        const usePoll = active && gamingTcpBusyPoll;
        const useBssid = active && gamingLockBssid;
        const useNoPs = active && gamingWifiNoPowerSave;
        const ethDev = (ethernetDevice || "eno1").replace(/[^a-zA-Z0-9._-]/g, "");

        let script = "PRIV_FAIL=0; " +
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "resolvectl flush-caches 2>/dev/null || true; ";

        // 1. Ahorro de energía Wi-Fi 802.11 (Power Save Off para evitar micro-cortes de beacon)
        if (useNoPs) {
            script += "if [ -e \"/sys/class/net/$WDEV\" ]; then sudo -n iw dev \"$WDEV\" set power_save off 2>/dev/null || PRIV_FAIL=1; fi; ";
        }

        // 2. TCP Notsent Lowat (16 KB) y reducción de txqueuelen (250) contra Bufferbloat (sin busy_poll)
        if (usePoll) {
            script += "sudo -n sysctl -w net.ipv4.tcp_notsent_lowat=16384 net.ipv4.tcp_slow_start_after_idle=0 net.ipv4.tcp_fastopen=3 net.ipv4.tcp_tw_reuse=1 >/dev/null 2>&1 || PRIV_FAIL=1; ";
            script += "if [ -e \"/sys/class/net/$WDEV\" ]; then sudo -n ip link set dev \"$WDEV\" txqueuelen 250 2>/dev/null || PRIV_FAIL=1; fi; ";
            script += "if [ -n \"$1\" ] && [ -e \"/sys/class/net/$1\" ]; then sudo -n ip link set dev \"$1\" txqueuelen 250 2>/dev/null || PRIV_FAIL=1; fi; ";
        } else {
            script += "sudo -n sysctl -w net.ipv4.tcp_notsent_lowat=131072 >/dev/null 2>&1 || PRIV_FAIL=1; ";
            script += "if [ -e \"/sys/class/net/$WDEV\" ]; then sudo -n ip link set dev \"$WDEV\" txqueuelen 1000 2>/dev/null || PRIV_FAIL=1; fi; ";
            script += "if [ -n \"$1\" ] && [ -e \"/sys/class/net/$1\" ]; then sudo -n ip link set dev \"$1\" txqueuelen 1000 2>/dev/null || PRIV_FAIL=1; fi; ";
        }

        // 3. Priorización QoS DSCP CS4/EF en cola de hardware WMM (nftables nimbo_gaming_qos) para paquetes UDP pequeños de juego y ACKs TCP
        script += "sudo -n nft list table inet nimbo_gaming_qos >/dev/null 2>&1 && { sudo -n nft delete table inet nimbo_gaming_qos 2>/dev/null || PRIV_FAIL=1; }; ";
        if (useQos) {
            script += "sudo -n nft 'add table inet nimbo_gaming_qos; " +
                "add chain inet nimbo_gaming_qos postrouting { type filter hook postrouting priority mangle; policy accept; }; " +
                "add rule inet nimbo_gaming_qos postrouting meta l4proto udp th dport != { 53, 123 } meta length < 380 ip dscp set cs4; " +
                "add rule inet nimbo_gaming_qos postrouting meta l4proto udp th dport != { 53, 123 } meta length < 380 ip6 dscp set cs4; " +
                "add rule inet nimbo_gaming_qos postrouting tcp flags & (syn | ack | fin | rst) == ack meta length < 128 ip dscp set cs4; " +
                "add rule inet nimbo_gaming_qos postrouting tcp flags & (syn | ack | fin | rst) == ack meta length < 128 ip6 dscp set cs4' 2>/dev/null || PRIV_FAIL=1; ";
        }

        // 4. Bloqueo de BSSID activo y PowerSave en NetworkManager para impedir escaneos periódicos de roaming (bgscan) durante partidas
        script += "CONN=$(nmcli -t -f GENERAL.CONNECTION dev show \"$WDEV\" 2>/dev/null | cut -d: -f2- | head -n1); " +
            "if [ -n \"$CONN\" ] && [ \"$CONN\" != \"--\" ]; then ";
        if (useBssid) {
            script += "BSSID=$(iw dev \"$WDEV\" link 2>/dev/null | awk '/Connected to/{print toupper($3); exit}'); " +
                "if [ -n \"$BSSID\" ]; then nmcli connection modify \"$CONN\" 802-11-wireless.bssid \"$BSSID\" 802-11-wireless.powersave " + (useNoPs ? "2" : "0") + " 2>/dev/null || true; fi; ";
        } else {
            script += "nmcli connection modify \"$CONN\" 802-11-wireless.bssid \"\" 802-11-wireless.powersave " + (useNoPs ? "2" : "0") + " 2>/dev/null || true; ";
        }
        script += "fi; exit \"$PRIV_FAIL\"";

        gamingPingApplyProc.running = false;
        gamingPingApplyProc.silentRun = Boolean(silent);
        gamingPingApplyProc.targetActive = Boolean(active);
        gamingPingApplyProc.command = ["sh", "-c", script, "sh", ethDev];
        gamingPingApplyProc.running = true;
    }

    function toggleGamingPingMode() {
        gamingPingMode = !gamingPingMode;
        applyGamingPingStack(false);
        if (gamingPingMode && !gamingPingTesting) {
            gamingPingTesting = true;
            gamingPingBurstProc.running = true;
        }
    }

    function toggleGamingPingSubOption(optKey) {
        if (optKey === "qos") gamingWmmDscpQos = !gamingWmmDscpQos;
        else if (optKey === "poll") gamingTcpBusyPoll = !gamingTcpBusyPoll;
        else if (optKey === "bssid") gamingLockBssid = !gamingLockBssid;
        else if (optKey === "nops") gamingWifiNoPowerSave = !gamingWifiNoPowerSave;
        if (!gamingPingMode && (gamingWmmDscpQos || gamingTcpBusyPoll || gamingLockBssid || gamingWifiNoPowerSave)) {
            gamingPingMode = true;
        }
        applyGamingPingStack(false);
    }

    function runGamingPingBoost() {
        if (!gamingPingMode) {
            gamingPingMode = true;
        }
        applyGamingPingStack(false);
        if (!gamingPingTesting) {
            gamingPingTesting = true;
            showWifiFeedback("Optimizando pila de red y midiendo ráfaga de 10 pings...");
            gamingPingBurstProc.running = true;
        }
    }

    property var dnsBenchProc: Process {
        command: [
            "sh", "-c",
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "GW=$(nmcli -t -f IP4.GATEWAY dev show \"$WDEV\" 2>/dev/null | cut -d: -f2 | head -n1); " +
            "p() { ping -c 1 -W 1 \"$1\" 2>/dev/null | awk -F'/' 'END{if($5!=\"\") printf \"%.1f\", $5; else print \"999\"}'; }; " +
            "R_GW=$(p \"${GW:-192.168.100.1}\"); " +
            "R_CF=$(p 1.1.1.1); " +
            "R_GG=$(p 8.8.8.8); " +
            "R_Q9=$(p 9.9.9.9); " +
            "R_AG=$(p 94.140.14.14); " +
            "printf '{\"auto\":%s,\"cloudflare\":%s,\"google\":%s,\"quad9\":%s,\"adguard\":%s}\\n' \"$R_GW\" \"$R_CF\" \"$R_GG\" \"$R_Q9\" \"$R_AG\""
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    const keys = ["auto", "cloudflare", "google", "quad9", "adguard"];
                    let bestId = "cloudflare";
                    let bestVal = 9999.0;
                    const formatted = {};
                    for (let i = 0; i < keys.length; i++) {
                        const k = keys[i];
                        const v = parseFloat(obj[k]);
                        if (!isNaN(v) && v < 900) {
                            formatted[k] = v.toFixed(1).replace(".", ",") + " ms";
                            if (v < bestVal) {
                                bestVal = v;
                                bestId = k;
                            }
                        } else {
                            formatted[k] = "Fallo";
                        }
                    }
                    svc.dnsBenchMs = formatted;
                    svc.dnsFastestId = bestId;
                    svc.showWifiFeedback("DNS más rápido: " + bestId.toUpperCase() + " (" + formatted[bestId] + ")");
                } catch (e) {}
                svc.dnsBenchmarking = false;
            }
        }
    }

    property var nmMonitorDebounceTimer: Timer {
        interval: 800
        repeat: false
        onTriggered: {
            svc.wifiInfoProc.running = true;
            svc.wifiSavedProc.running = true;
        }
    }

    property var wifiPskProc: Process {
        command: [
            "sh", "-c",
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "CONN=$(nmcli -t -f GENERAL.CONNECTION dev show \"$WDEV\" 2>/dev/null | cut -d: -f2-); " +
            "if [ -n \"$CONN\" ] && [ \"$CONN\" != \"--\" ]; then nmcli -s -g 802-11-wireless-security.psk connection show \"$CONN\" 2>/dev/null; fi"
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (s) svc.wifiSavedPsk = s;
            }
        }
    }

    onShowSavedPskChanged: {
        if (showSavedPsk && !wifiSavedPsk) {
            wifiPskProc.running = true;
        }
    }

    property var nmMonitorProc: Process {
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (!s || s === "NetworkManager is running") return;
                if (s.indexOf("cambió el perfil") !== -1 || s.indexOf("profile changed") !== -1) return;
                svc.nmMonitorDebounceTimer.restart();
            }
        }
    }

    property var wifiInfoProc: Process {
        command: [
            "sh", "-c",
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "printf 'WIFI_DEV|%s\\n' \"$WDEV\"; " +
            "WR=$(nmcli radio wifi 2>/dev/null || echo 'enabled'); " +
            "printf 'WIFI_RADIO|%s\\n' \"$WR\"; " +
            "ETH_DEV=$(nmcli -t -f DEVICE,TYPE,STATE dev status 2>/dev/null | awk -F: '$2==\"ethernet\" && $1 !~ /^veth/ && $3==\"connected\" {print $1; exit}'); " +
            "if [ -z \"$ETH_DEV\" ]; then ETH_DEV=$(nmcli -t -f DEVICE,TYPE dev status 2>/dev/null | awk -F: '$2==\"ethernet\" && $1 !~ /^veth/ {print $1; exit}'); fi; " +
            "if [ -n \"$ETH_DEV\" ]; then " +
            "  ETH_STATE=$(nmcli -t -f GENERAL.STATE dev show \"$ETH_DEV\" 2>/dev/null | cut -d: -f2-); " +
            "  ETH_CONN=$(nmcli -t -f GENERAL.CONNECTION dev show \"$ETH_DEV\" 2>/dev/null | cut -d: -f2-); " +
            "  ETH_MAC=$(nmcli -t -f GENERAL.HWADDR dev show \"$ETH_DEV\" 2>/dev/null | cut -d: -f2-); " +
            "  ETH_IP=$(nmcli -t -f IP4.ADDRESS dev show \"$ETH_DEV\" 2>/dev/null | head -n1 | cut -d: -f2- | cut -d/ -f1); " +
            "  ETH_GW=$(nmcli -t -f IP4.GATEWAY dev show \"$ETH_DEV\" 2>/dev/null | head -n1 | cut -d: -f2-); " +
            "  ETH_DNS=$(nmcli -t -f IP4.DNS dev show \"$ETH_DEV\" 2>/dev/null | cut -d: -f2- | paste -sd ', ' -); " +
            "  ETH_SPD=$(cat \"/sys/class/net/$ETH_DEV/speed\" 2>/dev/null || echo ''); " +
            "  ETH_DUP=$(cat \"/sys/class/net/$ETH_DEV/duplex\" 2>/dev/null || echo ''); " +
            "  printf 'ETH_INFO|%s|%s|%s|%s|%s|%s|%s|%s|%s\\n' \"$ETH_DEV\" \"$ETH_STATE\" \"$ETH_CONN\" \"$ETH_MAC\" \"$ETH_IP\" \"$ETH_GW\" \"$ETH_DNS\" \"$ETH_SPD\" \"$ETH_DUP\"; " +
            "else " +
            "  printf 'ETH_INFO|||||||||\\n'; " +
            "fi; " +
            "nmcli -t -f GENERAL.HWADDR,GENERAL.CONNECTION,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS dev show \"$WDEV\" 2>/dev/null; " +
            "iw dev \"$WDEV\" link 2>/dev/null; " +
            "VPN=$(nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | awk -F: '$2==\"vpn\"||$2==\"wireguard\"||$2==\"tun\"{print $1; exit}'); " +
            "nmcli -t -f NAME,TYPE,DEVICE,ACTIVE connection show 2>/dev/null | awk -F: '$2==\"vpn\"||$2==\"wireguard\"||$2==\"tun\"{gsub(/[|]/, \" \", $1); print \"VPN_ITEM|\" $1 \"|\" $2 \"|\" $3 \"|\" $4}'; " +
            "if ip -4 addr show tailscale0 >/dev/null 2>&1; then " +
            "  TS_IP=$(ip -4 -o addr show tailscale0 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n1); " +
            "  if [ -n \"$TS_IP\" ]; then " +
            "    printf 'VPN_ITEM|Tailscale|tailscale|tailscale0|yes\\n'; " +
            "    if [ -z \"$VPN\" ]; then VPN=\"Tailscale ($TS_IP)\"; fi; " +
            "  fi; " +
            "fi; " +
            "printf 'ACTIVE_VPN:%s\\n' \"$VPN\"; " +
            "HS_ACTIVE=0; HS_CONN=''; HS_SSID=''; " +
            "while IFS=: read -r C_NAME C_TYPE C_DEV C_ACT; do " +
            "  [ \"$C_TYPE\" = \"802-11-wireless\" ] || continue; " +
            "  W_MODE=$(nmcli -g 802-11-wireless.mode connection show \"$C_NAME\" 2>/dev/null || true); " +
            "  if [ \"$W_MODE\" = \"ap\" ] || [ \"$C_NAME\" = \"Hotspot\" ]; then " +
            "    HS_ACTIVE=1; HS_CONN=\"$C_NAME\"; " +
            "    HS_SSID=$(nmcli -g 802-11-wireless.ssid connection show \"$C_NAME\" 2>/dev/null || true); " +
            "    break; " +
            "  fi; " +
            "done <<EOF\n$(nmcli -t -f NAME,TYPE,DEVICE,ACTIVE connection show --active 2>/dev/null)\nEOF\n" +
            "printf 'HOTSPOT_INFO|%s|%s|%s\\n' \"$HS_ACTIVE\" \"$(printf '%s' \"$HS_CONN\" | tr '|' ' ')\" \"$(printf '%s' \"$HS_SSID\" | tr '|' ' ')\""
        ]
        running: false
        property var dnsList: []
        property var vpnBuf: []
        onStarted: {
            dnsList = [];
            vpnBuf = [];
        }
        onExited: {
            svc.vpnProfilesList = svc.wifiInfoProc.vpnBuf.slice();
        }
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (s.indexOf("WIFI_DEV|") === 0) {
                    const p = s.split("|");
                    const wd = (p[1] || "").trim();
                    if (wd.length > 0) svc.wifiDevice = wd;
                } else if (s.indexOf("WIFI_RADIO|") === 0) {
                    const p = s.split("|");
                    const wr = (p[1] || "").trim().toLowerCase() === "enabled";
                    svc.wifiEnabled = wr;
                } else if (s.indexOf("ETH_INFO|") === 0) {
                    const p = s.split("|");
                    const dev = (p[1] || "").trim();
                    const state = (p[2] || "").trim();
                    const conn = (p[3] || "").trim();
                    const mac = (p[4] || "").trim();
                    const ip = (p[5] || "").trim();
                    const gw = (p[6] || "").trim();
                    const dns = (p[7] || "").trim();
                    const spd = parseInt((p[8] || "").trim(), 10);
                    const dup = (p[9] || "").trim().toLowerCase();

                    if (dev.length > 0) svc.ethernetDevice = dev;
                    const isEthConn = state.indexOf("100") !== -1 || state.toLowerCase().indexOf("connected") !== -1;
                    svc.ethernetConnected = isEthConn;
                    svc.ethernetConnName = (conn && conn !== "--") ? conn : ("Ethernet · " + (dev || "eno1"));
                    svc.ethernetMacAddr = mac.length > 0 ? mac : "—";
                    svc.ethernetLocalIp = ip.length > 0 ? ip : "—";
                    svc.ethernetGateway = gw.length > 0 ? gw : "—";
                    svc.ethernetDns = dns.length > 0 ? dns.replace(/,/g, ", ") : "Automático";
                    svc.ethernetSpeed = (!isNaN(spd) && spd > 0) ? (spd + " Mbit/s") : (isEthConn ? "1000 Mbit/s" : "Sin enlace");
                    svc.ethernetDuplex = dup === "full" ? "Full Duplex" : (dup === "half" ? "Half Duplex" : "Auto-Neg");
                } else if (s.indexOf("GENERAL.HWADDR:") === 0) {
                    const val = s.substring("GENERAL.HWADDR:".length).trim();
                    if (val) svc.wifiMacAddr = val;
                } else if (s.indexOf("GENERAL.CONNECTION:") === 0) {
                    const val = s.substring("GENERAL.CONNECTION:".length).trim();
                    if (val && val !== "--") svc.currentWifiSsid = val;
                } else if (s.indexOf("freq:") === 0) {
                    const mhz = parseFloat(s.substring("freq:".length).trim()) || 0;
                    if (mhz > 0) {
                        const band = mhz >= 5000 ? "5 GHz" : "2.4 GHz";
                        svc.wifiFreqBand = band + " · " + Math.round(mhz) + " MHz";
                        if (mhz >= 5000) svc.wifiChannel = String(Math.round((mhz - 5000) / 5));
                        else if (mhz >= 2412) svc.wifiChannel = String(Math.round((mhz - 2407) / 5));
                    }
                } else if (s.indexOf("signal:") === 0) {
                    const dbm = parseInt(s.substring("signal:".length).trim());
                    if (!isNaN(dbm)) {
                        svc.wifiSignalPct = Math.min(100, Math.max(5, 2 * (dbm + 100)));
                    }
                } else if (s.indexOf("tx bitrate:") === 0) {
                    const ratePart = s.substring("tx bitrate:".length).trim().split(" ").slice(0, 2).join(" ");
                    if (ratePart) svc.wifiLinkRate = ratePart;
                } else if (s.indexOf("IP4.ADDRESS") === 0) {
                    const val = s.split(":").slice(1).join(":").trim();
                    if (val) svc.wifiLocalIp = val.split("/")[0];
                } else if (s.indexOf("IP4.GATEWAY") === 0) {
                    const val = s.split(":").slice(1).join(":").trim();
                    if (val) svc.wifiGateway = val;
                } else if (s.indexOf("IP4.DNS") === 0) {
                    const val = s.split(":").slice(1).join(":").trim();
                    if (val) {
                        svc.wifiInfoProc.dnsList.push(val);
                        svc.wifiActiveDns = svc.wifiInfoProc.dnsList.join(", ");
                        if (svc.wifiActiveDns.indexOf("1.1.1.1") !== -1) svc.wifiDnsPreset = "cloudflare";
                        else if (svc.wifiActiveDns.indexOf("8.8.8.8") !== -1) svc.wifiDnsPreset = "google";
                        else if (svc.wifiActiveDns.indexOf("9.9.9.9") !== -1) svc.wifiDnsPreset = "quad9";
                        else if (svc.wifiActiveDns.indexOf("94.140.14.14") !== -1) svc.wifiDnsPreset = "adguard";
                        else if (svc.wifiActiveDns === svc.wifiGateway) svc.wifiDnsPreset = "auto";
                        else svc.wifiDnsPreset = "custom";
                    }
                } else if (s.indexOf("SAVED_PSK:") === 0) {
                    svc.wifiSavedPsk = s.substring("SAVED_PSK:".length).trim();
                } else if (s.indexOf("ACTIVE_VPN:") === 0) {
                    const v = s.substring("ACTIVE_VPN:".length).trim();
                    svc.vpnStatusLabel = v.length > 0 ? ("Activa · " + v) : "Sin VPN activa";
                } else if (s.indexOf("VPN_ITEM|") === 0) {
                    const p = s.split("|");
                    const vName = (p[1] || "").trim();
                    const vType = (p[2] || "vpn").trim();
                    const vDev = (p[3] || "").trim();
                    const vActRaw = (p[4] || "").trim().toLowerCase();
                    const vAct = (vActRaw === "yes" || vActRaw === "1" || vActRaw === "true");
                    if (vName.length > 0) {
                        let dup = false;
                        for (let vi = 0; vi < svc.wifiInfoProc.vpnBuf.length; vi++) {
                            const prev = svc.wifiInfoProc.vpnBuf[vi];
                            if (prev && (prev.name === vName || (vDev === "tailscale0" && prev.device === "tailscale0"))) {
                                dup = true;
                                break;
                            }
                        }
                        if (!dup) {
                            svc.wifiInfoProc.vpnBuf.push({
                                name: vName,
                                type: vType,
                                device: vDev,
                                active: vAct
                            });
                        }
                    }
                } else if (s.indexOf("HOTSPOT_INFO|") === 0) {
                    const p = s.split("|");
                    const act = (p[1] || "").trim() === "1";
                    const cName = (p[2] || "").trim();
                    const hSsid = (p[3] || "").trim();
                    svc.hotspotActive = act;
                    svc.hotspotConnName = act ? cName : "";
                    if (act && hSsid.length > 0) {
                        svc.hotspotSsid = hSsid;
                    } else if (!act && (!svc.hotspotSsid || svc.hotspotSsid.length === 0)) {
                        svc.hotspotSsid = "Nimbo-AP";
                    }
                }
            }
        }
    }

    // Proceso ligero de 0 escaneos: lee solo los perfiles Wi-Fi guardados en NetworkManager
    property var wifiSavedProc: Process {
        property var buf: []
        onStarted: buf = []
        command: [
            "sh", "-c",
            "nmcli -t -f NAME,TYPE,DEVICE,AUTOCONNECT connection show 2>/dev/null | awk -F: '$2==\"802-11-wireless\"{print $1 \"|\" $3 \"|\" $4}'"
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                const parts = line.trim().split("|");
                if (parts.length >= 3 && parts[0].length > 0) {
                    const ssid = parts[0];
                    const dev = parts[1] || "";
                    const autoConn = parts[2] === "yes";
                    const isAct = (dev === svc.wifiDevice || (dev.length > 0 && dev !== "--") || ssid === svc.currentWifiSsid);
                    svc.wifiSavedProc.buf.push({
                        inUse: isAct,
                        active: isAct,
                        saved: true,
                        ssid: ssid,
                        chan: isAct ? svc.wifiChannel : "—",
                        band: isAct ? svc.wifiFreqBand.split(" · ")[0] : "Perfil guardado",
                        rate: isAct ? svc.wifiLinkRate : (autoConn ? "Autoconectar: Sí" : "Manual"),
                        signal: isAct ? svc.wifiSignalPct : 100,
                        security: "WPA Guardada"
                    });
                    const sorted = svc.wifiSavedProc.buf.slice().sort((a, b) => {
                        if (a.inUse && !b.inUse) return -1;
                        if (!a.inUse && b.inUse) return 1;
                        return a.ssid.localeCompare(b.ssid);
                    });
                    if (!svc.wifiShowingScanResults) {
                        svc.wifiNetworks = sorted;
                    }
                }
            }
        }
    }

    property var netVerifyProc: Process {
        command: [
            "sh", "-c",
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "CONN=$(nmcli networking connectivity 2>/dev/null || echo 'none'); " +
            "GW=$(ip route show default 2>/dev/null | awk '{print $3; exit}'); " +
            "if [ -z \"$GW\" ]; then GW=$(nmcli -t -f IP4.GATEWAY dev show \"$WDEV\" 2>/dev/null | cut -d: -f2 | head -n1); fi; " +
            "if [ -n \"$GW\" ]; then P_GW=$(ping -c 1 -W 1 \"$GW\" 2>/dev/null | awk -F'/' 'END{if($5!=\"\") printf \"%.1f ms\", $5; else print \"Fallo\"}'); else P_GW='Fallo'; fi; " +
            "P_NET=$(ping -c 1 -W 1 1.1.1.1 2>/dev/null | awk -F'/' 'END{if($5!=\"\") printf \"%.1f ms\", $5; else print \"Fallo\"}'); " +
            "if getent ahosts archlinux.org >/dev/null 2>&1; then DNS_OK='OK · Resuelve'; else DNS_OK='Fallo DNS'; fi; " +
            "printf '{\"conn\":\"%s\",\"gw\":\"%s\",\"net\":\"%s\",\"dns\":\"%s\"}\\n' \"$CONN\" \"$P_GW\" \"$P_NET\" \"$DNS_OK\""
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.conn) svc.internetState = obj.conn;
                    if (obj.gw) {
                        svc.pingGatewayMs = obj.gw.replace(".", ",");
                        svc.pingGatewayOk = obj.gw !== "Fallo";
                    }
                    if (obj.net) {
                        svc.pingInternetMs = obj.net.replace(".", ",");
                        svc.pingInternetOk = obj.net !== "Fallo";
                    }
                    if (obj.dns) {
                        svc.dnsResolveStatus = obj.dns;
                        svc.dnsResolveOk = obj.dns.indexOf("OK") === 0;
                    }
                } catch (e) {}
                svc.wifiTesting = false;
            }
        }
    }

    property var wifiScanProc: Process {
        property var buf: []
        property var chanCounts: ({})
        onStarted: {
            buf = [];
            chanCounts = ({});
        }
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,CHAN,FREQ,RATE,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "yes"]
        running: false
        onExited: {
            svc.wifiScanningNow = false;
            const entries = [];
            const list = svc.wifiNetworks || [];
            for (let i = 0; i < list.length; i++) {
                const n = list[i];
                if (n && n.ssid) {
                    const cleanSsid = String(n.ssid).replace(/[|;]/g, " ").trim();
                    entries.push(cleanSsid + "|" + (n.band || "Wi-Fi") + "|CH" + (n.chan || "-") + "|" + (n.signal || 0) + "%|" + (n.security || "WPA"));
                }
            }
            if (entries.length > 0) {
                svc.wifiScannedCatalogStr = entries.join(";;");
                if (svc.theme) svc.theme.saveSessionStateNow();
            }
            svc.showWifiFeedback("Escaneo completado: " + list.length + " redes anotadas en sesión");
        }
        stdout: SplitParser {
            onRead: line => {
                const parts = line.trim().split(":");
                if (parts.length >= 7 && parts[1].length > 0) {
                    const isAct = parts[0] === "*";
                    const ssid = parts[1];
                    const chan = parts[2] || "—";
                    const freq = parts[3] || "";
                    const rate = parts[4] || "";
                    const sig = parseInt(parts[5]) || 0;
                    const sec = parts[6] || "Abierta";
                    const bandLabel = freq.indexOf("5") === 0 ? "5 GHz" : (freq.indexOf("2") === 0 ? "2.4 GHz" : freq);

                    svc.wifiScanProc.chanCounts[chan] = (svc.wifiScanProc.chanCounts[chan] || 0) + 1;

                    if (isAct) {
                        svc.currentWifiSsid = ssid;
                        svc.wifiSignalPct = sig;
                        svc.wifiChannel = chan;
                        svc.wifiFreqBand = bandLabel + (freq ? (" · " + freq) : "");
                        svc.wifiLinkRate = rate;
                        svc.wifiSecurity = sec;
                    }
                    svc.wifiChannelPeers = svc.wifiScanProc.chanCounts[svc.wifiChannel] || 1;

                    let isSavedProfile = isAct;
                    const savedBuf = (svc.wifiSavedProc && svc.wifiSavedProc.buf) ? svc.wifiSavedProc.buf : [];
                    for (let k = 0; k < savedBuf.length; k++) {
                        if (savedBuf[k] && savedBuf[k].ssid === ssid) {
                            isSavedProfile = true;
                            break;
                        }
                    }

                    for (let i = 0; i < svc.wifiScanProc.buf.length; i++) {
                        if (svc.wifiScanProc.buf[i].ssid === ssid) {
                            if (isAct) svc.wifiScanProc.buf[i].inUse = true;
                            if (isSavedProfile) svc.wifiScanProc.buf[i].saved = true;
                            return;
                        }
                    }
                    svc.wifiScanProc.buf.push({
                        inUse: isAct,
                        active: isAct,
                        saved: isSavedProfile,
                        ssid: ssid,
                        chan: chan,
                        band: bandLabel,
                        rate: rate,
                        signal: sig,
                        security: sec
                    });
                    const sorted = svc.wifiScanProc.buf.slice().sort((a, b) => {
                        if (a.inUse && !b.inUse) return -1;
                        if (!a.inUse && b.inUse) return 1;
                        return b.signal - a.signal;
                    });
                    svc.wifiNetworks = sorted;
                }
            }
        }
    }

    function _findNativeBtDevice(mac) {
        if (!btAdapter || !mac) return null;
        const target = String(mac).trim().toUpperCase();
        const raw = (btAdapter.devices && btAdapter.devices.values)
            ? btAdapter.devices.values
            : ((Bluetooth.devices && Bluetooth.devices.values) ? Bluetooth.devices.values : []);
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i];
            if (d && String(d.address || "").trim().toUpperCase() === target) return d;
        }
        return null;
    }

    function toggleBluetooth() {
        const next = !btEnabled;
        showBtFeedback(next ? "Encendiendo radio Bluetooth..." : "Radio Bluetooth apagado");
        if (btAdapter) {
            btAdapter.enabled = next;
            return;
        }
        _fallbackBtEnabled = next;
        Quickshell.execDetached(["bluetoothctl", "power", next ? "on" : "off"]);
        btPostActionTimer.restart();
    }

    function refreshBluetoothDevices() {
        btShowingScanResults = false;
        if (btAdapter) {
            if (!btControllerMac) btMacResolveProc.running = true;
            return;
        }
        btInfoProc.running = true;
    }

    function rescanBluetooth() {
        if (btScanningNow) return;
        btShowingScanResults = true;
        showBtFeedback("Escaneando dispositivos cercanos durante 5 s...");
        if (btAdapter) {
            btAdapter.discovering = true;
            btScanStopTimer.restart();
            return;
        }
        _fallbackBtScanning = true;
        btScanProc.running = true;
    }

    function connectBluetoothDevice(mac, name) {
        if (!mac) return;
        showBtFeedback("Conectando a " + (name || mac) + "...");
        const dev = _findNativeBtDevice(mac);
        if (dev && typeof dev.connect === "function") {
            dev.connect();
            return;
        }
        Quickshell.execDetached(["bluetoothctl", "connect", String(mac)]);
        btPostActionTimer.restart();
    }

    function disconnectBluetoothDevice(mac, name) {
        if (!mac) return;
        showBtFeedback("Desconectando " + (name || mac) + "...");
        const dev = _findNativeBtDevice(mac);
        if (dev && typeof dev.disconnect === "function") {
            dev.disconnect();
            return;
        }
        Quickshell.execDetached(["bluetoothctl", "disconnect", String(mac)]);
        btPostActionTimer.restart();
    }

    function toggleTrustBluetoothDevice(mac, currentlyTrusted, name) {
        if (!mac) return;
        const nextTrust = !currentlyTrusted;
        showBtFeedback((nextTrust ? "Auto-conexión activada: " : "Auto-conexión desactivada: ") + (name || mac));
        const dev = _findNativeBtDevice(mac);
        if (dev) {
            dev.trusted = nextTrust;
            return;
        }
        Quickshell.execDetached(["bluetoothctl", nextTrust ? "trust" : "untrust", String(mac)]);
        btPostActionTimer.restart();
    }

    function forgetBluetoothDevice(mac, name) {
        if (!mac) return;
        showBtFeedback("Dispositivo olvidado: " + (name || mac));
        const dev = _findNativeBtDevice(mac);
        if (dev && typeof dev.forget === "function") {
            dev.forget();
            return;
        }
        Quickshell.execDetached(["bluetoothctl", "remove", String(mac)]);
        btPostActionTimer.restart();
    }

    function copyBtMac(mac) {
        if (!mac) return;
        Quickshell.execDetached(["wl-copy", String(mac)]);
        showBtFeedback("MAC copiada: " + mac);
    }

    function toggleBtDiscoverable() {
        const next = !btDiscoverable;
        showBtFeedback(next ? "Visible para otros equipos (180 s)" : "Modo oculto activado");
        if (btAdapter) {
            btAdapter.discoverable = next;
            return;
        }
        _fallbackBtDiscoverable = next;
        Quickshell.execDetached(["bluetoothctl", "discoverable", next ? "on" : "off"]);
        btPostActionTimer.restart();
    }

    function toggleBtPairable() {
        const next = !btPairable;
        showBtFeedback(next ? "Emparejamiento habilitado" : "Emparejamiento bloqueado");
        if (btAdapter) {
            btAdapter.pairable = next;
            return;
        }
        _fallbackBtPairable = next;
        Quickshell.execDetached(["bluetoothctl", "pairable", next ? "on" : "off"]);
        btPostActionTimer.restart();
    }

    function setBtControllerAlias(alias) {
        const clean = (alias || "").trim();
        if (clean.length === 0) return;
        _fallbackBtControllerName = clean;
        showBtFeedback("Alias Bluetooth actualizado a: " + clean);
        Quickshell.execDetached(["bluetoothctl", "system-alias", clean]);
    }

    function setBtAudioProfile(profile) {
        btAudioProfile = profile;
        if (profile === "a2dp-sink") {
            btAudioCodec = "AAC / SBC-XQ (Estéreo 48 kHz)";
            showBtFeedback("Perfil cambiado a Alta Fidelidad A2DP");
        } else if (profile === "headset-head-unit") {
            btAudioCodec = "mSBC / CVSD Bidireccional (Con Micrófono)";
            showBtFeedback("Perfil cambiado a Manos Libres HFP/HSP");
        } else {
            btAudioCodec = "Flujo de audio desactivado";
            showBtFeedback("Audio Bluetooth desactivado en PipeWire");
        }
        Quickshell.execDetached([
            "sh", "-c",
            "CARD=$(pactl list cards short 2>/dev/null | awk '/bluez_card/{print $2; exit}'); " +
            "if [ -n \"$CARD\" ]; then pactl set-card-profile \"$CARD\" \"$1\" 2>/dev/null; fi",
            "--",
            String(profile)
        ]);
    }

    function setBtLatencyOffset(ms) {
        btLatencyOffsetMs = ms;
        const micros = ms * 1000;
        showBtFeedback("Compensación A/V ajustada a " + (ms >= 0 ? "+" : "") + ms + " ms");
        Quickshell.execDetached([
            "sh", "-c",
            "CARD=$(pactl list cards short 2>/dev/null | awk '/bluez_card/{print $2; exit}'); " +
            "if [ -n \"$CARD\" ]; then pactl set-port-latency-offset \"$CARD\" headset-output \"$1\" 2>/dev/null || pactl set-port-latency-offset \"$CARD\" a2dp-output \"$1\" 2>/dev/null; fi",
            "--",
            String(micros)
        ]);
    }

    function restartBtStack() {
        showBtFeedback("Reiniciando controlador Bluetooth...");
        if (btAdapter) {
            btAdapter.enabled = false;
            Quickshell.execDetached(["sh", "-c", "sleep 0.4 && bluetoothctl power on"]);
            return;
        }
        Quickshell.execDetached(["sh", "-c", "bluetoothctl power off && sleep 0.4 && bluetoothctl power on"]);
        btPostActionTimer.restart();
    }

    // Fallback por lotes en una sola invocación cuando Bluetooth.defaultAdapter no está disponible (sin bucle N+1 bluetoothctl info)
    property var btInfoProc: Process {
        property var devBuf: []
        onStarted: devBuf = []
        command: [
            "sh", "-c",
            "DEVS=$(bluetoothctl devices 2>/dev/null); " +
            "{ printf 'show\\n'; printf '%s\\n' \"$DEVS\" | awk '/^Device /{print \"info \" $2}'; } | bluetoothctl 2>/dev/null | awk '" +
            "/^Controller /{c_mac=$2} " +
            "/^[[:space:]]*Alias:/ && !in_dev {sub(/^[[:space:]]*Alias:[[:space:]]*/, \"\"); c_alias=$0} " +
            "/^[[:space:]]*Powered:/{c_pwr=$2} " +
            "/^[[:space:]]*Discoverable:/{c_disc=$2} " +
            "/^[[:space:]]*Pairable:/{c_pair=$2} " +
            "function flush_dev(){ if (d_mac != \"\") printf \"DEV|%s|%s|%s|%s|%s|%s|%s|BR/EDR\\n\", d_mac, d_name, d_conn, d_pair, d_trust, d_icon, d_bat } " +
            "/^Device /{ flush_dev(); in_dev=1; d_mac=$2; d_name=d_mac; d_conn=\"no\"; d_pair=\"no\"; d_trust=\"no\"; d_icon=\"\"; d_bat=\"\" } " +
            "in_dev && /^[[:space:]]*Alias:/{ sub(/^[[:space:]]*Alias:[[:space:]]*/, \"\"); d_name=$0 } " +
            "in_dev && /^[[:space:]]*Connected:/{ d_conn=$2 } " +
            "in_dev && /^[[:space:]]*Paired:/{ d_pair=$2 } " +
            "in_dev && /^[[:space:]]*Trusted:/{ d_trust=$2 } " +
            "in_dev && /^[[:space:]]*Icon:/{ d_icon=$2 } " +
            "in_dev && /Battery Percentage:/{ match($0, /\\([0-9]+\\)/); if (RSTART>0) d_bat=substr($0, RSTART+1, RLENGTH-2) } " +
            "END{ printf \"CTRL|%s|%s|%s|%s|%s\\n\", c_mac, c_alias, c_pwr, c_disc, c_pair; flush_dev() }'"
        ]
        running: false
        onExited: {
            if (svc.btInfoProc.devBuf.length > 0) {
                const sorted = svc.btInfoProc.devBuf.slice().sort((a, b) => {
                    if (a.connected && !b.connected) return -1;
                    if (!a.connected && b.connected) return 1;
                    if (a.trusted && !b.trusted) return -1;
                    if (!a.trusted && b.trusted) return 1;
                    return a.name.localeCompare(b.name);
                });
                svc._fallbackBtDevices = sorted;
            }
        }
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (s.indexOf("CTRL|") === 0) {
                    const p = s.split("|");
                    if (p[1]) svc.btControllerMac = p[1];
                    if (p[2]) svc._fallbackBtControllerName = p[2];
                    if (p[3]) svc._fallbackBtEnabled = (p[3] === "yes");
                    if (p[4]) svc._fallbackBtDiscoverable = (p[4] === "yes");
                    if (p[5]) svc._fallbackBtPairable = (p[5] === "yes");
                } else if (s.indexOf("DEV|") === 0) {
                    const p = s.split("|");
                    const mac = p[1] || "";
                    const name = p[2] || mac;
                    const conn = p[3] === "yes";
                    const pair = p[4] === "yes";
                    const trust = p[5] === "yes";
                    const rawIcon = (p[6] || "").toLowerCase();
                    const bat = parseInt(p[7]);
                    const le = p[8] || "BR/EDR";

                    let iconName = "bluetooth";
                    let cat = "Periférico Bluetooth";
                    let trans = le + " · Estándar";
                    if (rawIcon.indexOf("audio") !== -1 || rawIcon.indexOf("headset") !== -1 || rawIcon.indexOf("headphones") !== -1 || name.toLowerCase().indexOf("buds") !== -1) {
                        iconName = "headphones";
                        cat = "Audio · Auriculares";
                        trans = le + " · A2DP / HFP";
                    } else if (rawIcon.indexOf("gaming") !== -1 || rawIcon.indexOf("joypad") !== -1 || name.toLowerCase().indexOf("controller") !== -1 || name.toLowerCase().indexOf("xbox") !== -1) {
                        iconName = "gamepad";
                        cat = "Gaming · Mando";
                        trans = le + " · HID Baja Latencia";
                    } else if (rawIcon.indexOf("keyboard") !== -1 || rawIcon.indexOf("input") !== -1) {
                        iconName = "keyboard";
                        cat = "Entrada · Teclado/Ratón";
                        trans = le + " · HID";
                    }

                    svc.btInfoProc.devBuf.push({
                        mac: mac,
                        name: name,
                        icon: iconName,
                        category: cat,
                        transport: trans,
                        connected: conn,
                        paired: pair,
                        trusted: trust,
                        battery: isNaN(bat) ? -1 : bat
                    });
                }
            }
        }
    }

    // Escaneo fallback bajo demanda de 5 segundos (solo si Bluetooth.defaultAdapter no existe)
    property var btScanProc: Process {
        command: [
            "sh", "-c",
            "bluetoothctl --timeout 5 scan on >/dev/null 2>&1"
        ]
        running: false
        onExited: {
            svc._fallbackBtScanning = false;
            svc.btInfoProc.running = true;
            svc.showBtFeedback("Escaneo Bluetooth finalizado");
        }
    }
}
