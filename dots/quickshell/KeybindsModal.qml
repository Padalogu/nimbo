import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// =============================================================================
// NIMBO · GUÍA VISUAL DE ATAJOS DE TECLADO
// Rediseño orgánico con cráter Bézier líquido superior, burbuja circular flotante y filas limpias sin cajas Bento
// =============================================================================
PanelWindow {
    id: kbModal

    required property var theme
    readonly property bool isOpen: theme.shellReady && theme.activeOverlay === "keybinds"

    visible: isOpen
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-keybinds"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (isOpen && !theme.screenshotStudioOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    implicitWidth: Math.min(1080, Math.max(820, (screen ? screen.width : 1920) - 44))
    implicitHeight: Math.min(736, Math.max(500, (screen ? screen.height : 1080) - 56))

    property string activeCategory: "all"
    property string searchQuery: ""
    property int selectedIndex: 0
    property string lastTriggeredLabel: ""
    property bool recorderExpanded: false
    property bool isRecordingKeys: false
    property string recordedCombo: ""
    property string recorderTitle: ""
    property string recorderKind: "ipc"
    property string recorderTarget: ""

    Timer {
        id: feedbackClearTimer
        interval: 2200
        repeat: false
        onTriggered: kbModal.lastTriggeredLabel = ""
    }

    onIsOpenChanged: {
        if (isOpen) {
            kbSearchInput.text = "";
            searchQuery = "";
            selectedIndex = 0;
            isRecordingKeys = false;
            recorderExpanded = (activeCategory === "custom");
            kbCardRoot.forceActiveFocus();
        } else {
            isRecordingKeys = false;
        }
    }

    onActiveCategoryChanged: {
        kbCardRoot.triggerMorph();
        if (activeCategory === "custom") {
            recorderExpanded = true;
        }
    }

    readonly property var categories: [
        { id: "all",        label: "Todos",          icon: "apps" },
        { id: "paneles",    label: "Paneles",        icon: "panel-bottom" },
        { id: "ventanas",   label: "Ventanas",       icon: "maximize" },
        { id: "espacios",   label: "Escritorios",    icon: "layers" },
        { id: "fondos",     label: "Fondos",         icon: "image" },
        { id: "apps",       label: "Apps",           icon: "terminal" },
        { id: "multimedia", label: "Media",          icon: "volume" },
        { id: "custom",     label: "Personalizados", icon: "sparkles" }
    ]

    readonly property var builtInKeybinds: [
        // 1. PANELES NIMBO (Inicial Mnemónica Directa con SUPER)
        {
            cat: "paneles",
            keys: ["SUPER", "A"],
            altKeys: ["SUPER + Espacio", "SUPER (soltar)"],
            title: "A · Aplicaciones (Lanzador)",
            desc: "Abre el buscador instantáneo de aplicaciones en la fila central (Home Row izquierda).",
            ipc: "toggleLauncher"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "P"],
            altKeys: [],
            title: "P · Panel de Control",
            desc: "Panel rápido de Wi-Fi, Bluetooth, modo oscuro, teclado, audio, brillo y energía.",
            ipc: "toggleControlCenter"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "I"],
            altKeys: ["SUPER + SHIFT + I (Tema)"],
            title: "I · Interfaz y Ajustes de Nimbo",
            desc: "Abre la configuración declarativa de Nimbo (con SHIFT + I alterna Tema Claro/Oscuro).",
            ipc: "toggleSettings"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "R"],
            altKeys: ["CTRL + SHIFT + Esc"],
            title: "R · Rendimiento y Térmicas",
            desc: "Telemetría en vivo de CPU, GPU integrada/dedicada, RAM, consumo en W y ventiladores.",
            ipc: "togglePerformance"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "N"],
            altKeys: ["SUPER + SHIFT + N (DND)"],
            title: "N · Notificaciones",
            desc: "Bandeja de notificaciones D-Bus y botón View (con SHIFT + N activa No Molestar).",
            ipc: "toggleNotifications"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "CTRL", "N"],
            altKeys: ["SUPER + SHIFT + D (DND)"],
            title: "Limpiar bandeja de notificaciones",
            desc: "Descarta todas las notificaciones acumuladas en la bandeja de Nimbo.",
            ipc: "clearNotifications"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "O"],
            altKeys: ["SUPER + ALT + O (Clima)"],
            title: "O · Organizador y Calendario",
            desc: "Vista mensual de calendario y agenda (con ALT + O abre Hora y Clima; con SHIFT + O auto-oculta barra).",
            ipc: "toggleCalendar"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "ALT", "O"],
            altKeys: ["SUPER + CTRL + O"],
            title: "ALT + O · Hora, Clima y Alarmas",
            desc: "Panel meteorológico con pronóstico horario, curvas térmicas, reloj mundial y temporizadores.",
            ipc: "toggleClock"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "X"],
            altKeys: ["SUPER + ALT + E", "SUPER + SHIFT + X (Bloquear)"],
            title: "X · Energía, Batería y Sesión",
            desc: "Perfiles térmicos Ahorro/Equilibrado/Rendimiento y sesión (con SHIFT + X bloquea pantalla).",
            ipc: "togglePower"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "ALT", "F"],
            altKeys: [],
            title: "ALT + F · Panel de Ventiladores",
            desc: "Abre directamente el control térmico y curvas de ventiladores (NBFC) de Nimbo.",
            ipc: "toggleFans"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "ALT", "W"],
            altKeys: [],
            title: "ALT + W · Subpanel Wi-Fi y Red",
            desc: "Escaneo de redes Wi-Fi, tráfico en tiempo real, speedtest y selector de DNS.",
            ipc: "toggleWifi"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "ALT", "B"],
            altKeys: [],
            title: "ALT + B · Subpanel Bluetooth",
            desc: "Emparejamiento de dispositivos Bluetooth, códecs de audio y batería.",
            ipc: "toggleBluetooth"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "ALT", "A"],
            altKeys: ["CTRL + ALT + V"],
            title: "ALT + A · Subpanel Audio PipeWire",
            desc: "Salidas/entradas de audio, sobreamplificación al 150% y latencia Quantum.",
            ipc: "toggleSound"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "ALT", "T"],
            altKeys: ["SUPER + ALT + I (Cambiar idioma)"],
            title: "ALT + T · Subpanel Teclado e Idioma",
            desc: "Abre el selector de distribución XKB (con SUPER + ALT + I o ALT + SHIFT cambia de idioma al instante).",
            ipc: "toggleKeyboard"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "ALT", "I"],
            altKeys: ["ALT + SHIFT"],
            title: "ALT + I · Alternar Idioma de Teclado",
            desc: "Cambia inmediatamente entre las distribuciones activas (LATAM / ES / US) sin abrir menús.",
            ipc: "switchKeyboardLayout"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "ALT", "Tab"],
            altKeys: ["SUPER + Grave", "Click central en E1"],
            title: "ALT + Tab · Exposé de Ventanas en Vivo",
            desc: "Muestra miniaturas Wayland en tiempo real de todas las ventanas, escritorios E1–E9 y Super Ventanas.",
            ipc: "toggleOverview"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "SHIFT", "."],
            altKeys: ["SUPER + /", "SUPER + F1"],
            title: "SHIFT + . · Guía de Atajos de Nimbo",
            desc: "Muestra u oculta esta ventana interactiva de referencia ergonómica de teclado.",
            ipc: "toggleKeybinds"
        },
        {
            cat: "paneles",
            keys: ["SUPER", "Esc"],
            altKeys: ["Esc"],
            title: "Esc · Cerrar panel o estudio activo",
            desc: "Cierra inmediatamente cualquier ventana emergente, carrusel, subpanel o estudio abierto.",
            ipc: "closeAll"
        },

        // 2. FONDOS WAYWALLEN, TEMA Y BARRA
        {
            cat: "fondos",
            keys: ["SUPER", "W"],
            altKeys: ["Clic der. logo n"],
            title: "W · Wallpapers (Carrusel Circular)",
            desc: "Abre el selector circular de 5 discos y medias lunas conectado al motor Waywallen.",
            ipc: "toggleWallpapers"
        },
        {
            cat: "fondos",
            keys: ["SUPER", "SHIFT", "W"],
            altKeys: ["SUPER + ]", "SUPER + +"],
            title: "SHIFT + W · Siguiente fondo Waywallen",
            desc: "Avanza al siguiente fondo del catálogo y lo aplica en vivo con onda expansiva.",
            ipc: "nextWallpaper"
        },
        {
            cat: "fondos",
            keys: ["SUPER", "CTRL", "W"],
            altKeys: ["SUPER + [", "SUPER + ´"],
            title: "CTRL + W · Fondo anterior Waywallen",
            desc: "Retrocede al fondo anterior del catálogo y lo aplica inmediatamente en Waywallen.",
            ipc: "prevWallpaper"
        },
        {
            cat: "fondos",
            keys: ["SUPER", "ALT", "P"],
            altKeys: [],
            title: "ALT + P · Pausar / Reanudar Fondo en Vídeo",
            desc: "Congela o reanuda la reproducción de fondos animados MP4/WebM en Waywallen para ahorrar GPU.",
            ipc: "toggleWallpaperPause"
        },
        {
            cat: "fondos",
            keys: ["SUPER", "SHIFT", "I"],
            altKeys: [],
            title: "SHIFT + I · Alternar Tema Claro / Oscuro",
            desc: "Cambia toda la paleta del shell entre Papel Cálido (#F6F6F2) y Pizarra Nocturna (#20262A).",
            ipc: "toggleTheme"
        },
        {
            cat: "fondos",
            keys: ["SUPER", "SHIFT", "B"],
            altKeys: [],
            title: "SHIFT + B · Rotar posición de la Barra",
            desc: "Mueve la barra e isla dinámicamente entre Inferior → Izquierda → Superior → Derecha.",
            ipc: "cycleBarPosition"
        },
        {
            cat: "fondos",
            keys: ["SUPER", "SHIFT", "O"],
            altKeys: ["SUPER + CTRL + B"],
            title: "SHIFT + O · Auto-ocultar barra",
            desc: "Cede el 100% de la pantalla a las aplicaciones y revela la barra al acercar el cursor al borde.",
            ipc: "toggleAutoHide"
        },
        {
            cat: "fondos",
            keys: ["SUPER", "ALT", "N"],
            altKeys: [],
            title: "ALT + N · Filtro de Luz Nocturna",
            desc: "Activa o desactiva la temperatura cálida de pantalla (4200K) para descanso visual.",
            ipc: "toggleNightLight"
        },
        {
            cat: "fondos",
            keys: ["SUPER", "ALT", "C"],
            altKeys: [],
            title: "ALT + C · Modo Cafeína",
            desc: "Inhibe el apagado automático de pantalla y la suspensión mientras esté activo.",
            ipc: "toggleCaffeine"
        },
        {
            cat: "fondos",
            keys: ["SUPER", "SHIFT", "R"],
            altKeys: ["CTRL + SUPER + ALT + R"],
            title: "SHIFT + R · Recargar Configuración en Vivo",
            desc: "Sincroniza nimbo.conf y Hyprland al instante sin cerrar el navegador ni aplicaciones abiertas.",
            ipc: "reloadConfig"
        },

        // 3. VENTANAS (Mano Derecha HJKL/Flechas + Mano Izquierda Q F Z Y V G P)
        {
            cat: "ventanas",
            keys: ["SUPER", "F"],
            altKeys: ["SUPER + Z", "SUPER + Backspace"],
            title: "F / Z · Enfocar 1 Ventana (Con Bordes del UI)",
            desc: "Expande la app enfocada sobre las demás respetando la barra Nimbo, los márgenes (gaps) y el borde redondeado.",
            hyprEval: "hl.dispatch(hl.dsp.window.fullscreen({ mode = 'maximized' }))"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "SHIFT", "F"],
            altKeys: ["F11"],
            title: "SHIFT + F · Pantalla Completa Total (Sin UI)",
            desc: "Pantalla completa real para juegos o vídeo: cubre toda la pantalla ocultando la barra Nimbo y los bordes.",
            hyprEval: "hl.dispatch(hl.dsp.window.fullscreen({ mode = 'fullscreen' }))"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "CTRL", "F"],
            altKeys: [],
            title: "CTRL + F · Pseudomosaico (Ancho Confortable)",
            desc: "Mantiene la ventana centrada con su tamaño preferido dentro de su celda del mosaico sin estirarla.",
            hyprEval: "hl.dispatch(hl.dsp.window.pseudo())"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "SHIFT", "Z"],
            altKeys: ["CTRL + SUPER + \\"],
            title: "SHIFT + Z · Enfoque Flotante Centrado (78%)",
            desc: "Desacopla la ventana activa a modo flotante al 78%×80% centrada sobre el escritorio respetando la UI.",
            hyprEval: "local a = hl.get_active_window(); if a then if not a.floating then hl.dispatch(hl.dsp.window.float()); local sz = require('utils.functions').resize_by_screen(78, 80); if sz then hl.dispatch(hl.dsp.window.resize(sz)) end end; hl.dispatch(hl.dsp.window.center()); hl.dispatch(hl.dsp.window.bring_to_top()) end"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "Y"],
            altKeys: ["SUPER + '"],
            title: "Y · Rotar Divisor Horizontal / Vertical",
            desc: "Cambia la orientación del divisor entre las ventanas en mosaico (lado a lado ↔ arriba/abajo).",
            hyprEval: "hl.dispatch(hl.dsp.layout('togglesplit'))"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "SHIFT", "Y"],
            altKeys: [],
            title: "SHIFT + Y · Intercambiar Ventanas del Divisor",
            desc: "Intercambia inmediatamente la posición de las 2 ventanas de la división actual del mosaico.",
            hyprEval: "hl.dispatch(hl.dsp.layout('swapsplit'))"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "H J K L"],
            altKeys: ["SUPER + Flechas"],
            title: "HJKL · Mover foco entre ventanas",
            desc: "Mueve el foco en Home Row: H (Izquierda), J (Abajo), K (Arriba), L (Derecha).",
            hyprEval: "hl.dispatch(hl.dsp.window.cycle_next())"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "SHIFT", "H J K L"],
            altKeys: ["SUPER + SHIFT + Flechas"],
            title: "SHIFT + HJKL · Mover ventana en mosaico",
            desc: "Desplaza o intercambia la ventana activa hacia H (Izq), J (Abajo), K (Arriba), L (Der).",
            hyprEval: "hl.dispatch(hl.dsp.window.move({ direction = 'right' }))"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "ALT", "H J K L"],
            altKeys: ["SUPER + ALT + Flechas", "SUPER + - / +"],
            title: "ALT + HJKL · Redimensionar ventana",
            desc: "Ajusta ancho y alto de la ventana activa desde el Home Row sin buscar signos.",
            hyprEval: "require('utils.functions').resize_active_window(10, 0)()"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "Q"],
            altKeys: [],
            title: "Q · Quit (Cerrar ventana activa)",
            desc: "Cierra limpiamente la ventana enfocada en Hyprland con el meñique izquierdo.",
            hyprEval: "hl.dispatch(hl.dsp.window.close())"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "SHIFT", "V"],
            altKeys: ["SUPER + ALT + Espacio"],
            title: "SHIFT + V · Ventana libre flotante",
            desc: "Alterna entre modo mosaico (tiling) y ventana flotante libre.",
            hyprEval: "hl.dispatch(hl.dsp.window.float())"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "SHIFT", "P"],
            altKeys: ["SUPER + CTRL + P (Fijar Pin)"],
            title: "SHIFT + P · Modo Picture-in-Picture (PiP)",
            desc: "Alterna la ventana entre miniatura PiP opaca (esquina inferior derecha, fija en todos los escritorios) y su estado normal.",
            hyprEval: "require('utils.functions').toggle_pip(hl.get_active_window())"
        },
        {
            cat: "ventanas",
            keys: ["SUPER", "G"],
            altKeys: ["SUPER + ,", "SUPER + SHIFT + G (Sacar)", "SUPER + ALT + G (Siguiente)"],
            title: "G · Grupo de pestañas de ventanas",
            desc: "Agrupa varias apps en 1 solo contenedor con pestañas (ALT + G cambia de pestaña, SHIFT + G la saca).",
            hyprEval: "hl.dispatch(hl.dsp.group.toggle())"
        },
        {
            cat: "ventanas",
            keys: ["ALT", "Tab"],
            altKeys: ["ALT + SHIFT + Tab", "CTRL + ALT + Tab (Grupo)"],
            title: "Ciclar rápido entre ventanas",
            desc: "Alterna el foco entre las ventanas abiertas del espacio de trabajo actual.",
            hyprEval: "hl.dispatch(hl.dsp.window.cycle_next())"
        },

        // 4. ESCRITORIOS E ISLAS
        {
            cat: "espacios",
            keys: ["SUPER", "1 .. 5"],
            altKeys: ["SUPER + Tab"],
            title: "Cambiar Punto de Ventana (1..5)",
            desc: "Salta entre los puntos de ventanas visibles (1 a 5) dentro del escritorio actual.",
            ipc: "nextDot"
        },
        {
            cat: "espacios",
            keys: ["SUPER", "SHIFT", "1 .. 5"],
            altKeys: ["SUPER + ALT + 1..5"],
            title: "SHIFT + 1..5 · Mover ventana a Punto",
            desc: "Traslada la ventana enfocada a otro punto dentro del escritorio actual.",
            hyprEval: "hl.dispatch(hl.dsp.window.move({ workspace = '+1' }))"
        },
        {
            cat: "espacios",
            keys: ["CTRL", "SUPER", "H / L"],
            altKeys: ["CTRL + SUPER + Flechas", "SUPER + AvPág / RePág", "CTRL + SUPER + 1..9"],
            title: "Navegar entre Escritorios (1..9)",
            desc: "Cambia al escritorio siguiente o anterior (o lo crea al avanzar) con máximo 5 ventanas por escritorio.",
            ipc: "nextDesktop"
        },
        {
            cat: "espacios",
            keys: ["CTRL", "SUPER", "SHIFT", "H / L"],
            altKeys: ["CTRL + SUPER + SHIFT + Flechas", "SUPER + ALT + AvPág / RePág"],
            title: "Mover ventana a otro Escritorio",
            desc: "Traslada la ventana activa al escritorio siguiente o anterior y lo enfoca.",
            ipc: "moveWindowNextDesktop"
        },
        {
            cat: "espacios",
            keys: ["SUPER", "S"],
            altKeys: ["SUPER + ALT + S (Ocultar)", "SUPER + CTRL + Z (Restaurar)"],
            title: "S · Super Desktop General (Scratchpad)",
            desc: "Muestra el bolsillo flotante (ALT + S guarda la ventana activa en segundo plano; CTRL + Z la restaura).",
            ipc: "toggleSuperDesktop",
            ipcArg: "special"
        },
        {
            cat: "espacios",
            keys: ["SUPER", "D"],
            altKeys: ["SUPER + ALT + D (Enviar)"],
            title: "D · Discord y Comunicación (Super Desktop)",
            desc: "Despliega la capa rápida dedicada a Vesktop/Discord y mensajería en el dedo medio.",
            ipc: "toggleSuperDesktop",
            ipcArg: "communication"
        },
        {
            cat: "espacios",
            keys: ["SUPER", "M"],
            altKeys: ["SUPER + SHIFT + M (App)"],
            title: "M · Música (Super Desktop)",
            desc: "Despliega la capa rápida musical sin cambiar de isla (con SHIFT + M abre el reproductor).",
            ipc: "toggleSuperDesktop",
            ipcArg: "music"
        },

        // 5. APLICACIONES DEL DOCK (Iniciales Directas T E B C M)
        {
            cat: "apps",
            keys: ["SUPER", "T"],
            altKeys: ["SUPER + Enter", "SHIFT + T (Nueva)"],
            title: "T · Terminal (Enfocar / Abrir)",
            desc: "Enfoca tu terminal abierta cambiando de isla o abre una nueva (SHIFT + T fuerza nueva).",
            ipc: "launchSlot",
            ipcArg: "terminal"
        },
        {
            cat: "apps",
            keys: ["SUPER", "E"],
            altKeys: ["SUPER + SHIFT + E (Yazi)"],
            title: "E · Explorador de Archivos",
            desc: "Enfoca o lanza el gestor de archivos de nimbo.conf (con SHIFT + E abre Yazi flotante).",
            ipc: "launchSlot",
            ipcArg: "archivos"
        },
        {
            cat: "apps",
            keys: ["SUPER", "B"],
            altKeys: [],
            title: "B · Browser (Navegador Web)",
            desc: "Salta a la isla donde esté tu navegador (Floorp/Firefox) o lo lanza si está cerrado.",
            ipc: "launchSlot",
            ipcArg: "navegador"
        },
        {
            cat: "apps",
            keys: ["SUPER", "C"],
            altKeys: ["SUPER + SHIFT + C (Color)"],
            title: "C · Código (Editor IDE)",
            desc: "Salta a la isla de tu IDE (Antigravity/VS Code) o lo inicia (con SHIFT + C abre Hyprpicker).",
            ipc: "launchSlot",
            ipcArg: "codigo"
        },
        {
            cat: "apps",
            keys: ["SUPER", "SHIFT", "M"],
            altKeys: ["SUPER + ALT + M"],
            title: "SHIFT + M · Reproductor de Música",
            desc: "Lanza o enfoca el reproductor musical configurado en nimbo.conf (Elisa / Spotify).",
            ipc: "launchSlot",
            ipcArg: "musica"
        },
        {
            cat: "apps",
            keys: ["SUPER", "SHIFT", "E"],
            altKeys: [],
            title: "SHIFT + E · Yazi Terminal Flotante",
            desc: "Abre el gestor ultrarrápido de archivos por teclado Yazi en ventana flotante al 75%.",
            cmd: "kitty --class yazi-float -e yazi"
        },

        // 6. MULTIMEDIA, AUDIO Y CAPTURAS
        {
            cat: "multimedia",
            keys: ["SUPER", "SHIFT", "S"],
            altKeys: ["Impr Pant"],
            title: "SHIFT + S · Estudio de Capturas (Región)",
            desc: "Congela la pantalla y abre el estudio interactivo con recorte libre, anotación, OCR y QR.",
            ipc: "toggleScreenshot"
        },
        {
            cat: "multimedia",
            keys: ["SUPER", "CTRL", "S"],
            altKeys: ["SHIFT + Impr Pant"],
            title: "CTRL + S · Capturar Ventana Específica",
            desc: "Abre el estudio de captura seleccionando automáticamente los bordes de la ventana activa.",
            ipc: "screenshotWindow"
        },
        {
            cat: "multimedia",
            keys: ["SUPER", "Impr"],
            altKeys: [],
            title: "SUPER + Impr · Captura Pantalla Completa",
            desc: "Captura todo el monitor inmediatamente en el estudio de recorte de Nimbo.",
            ipc: "screenshotFull"
        },
        {
            cat: "multimedia",
            keys: ["SUPER", "ALT", "R"],
            altKeys: ["CTRL + ALT + R"],
            title: "ALT + R · Grabar Vídeo de Pantalla",
            desc: "Inicia o detiene la grabación de vídeo del escritorio o región seleccionada (MP4).",
            ipc: "screenshotVideo"
        },
        {
            cat: "multimedia",
            keys: ["SUPER", "V"],
            altKeys: ["Tab (Imágenes / Emojis)"],
            title: "V · Portapapeles de Texto",
            desc: "Abre el gestor de portapapeles de Nimbo con filtros por enlaces/código y fijado (^P).",
            ipc: "toggleClipboard"
        },
        {
            cat: "multimedia",
            keys: ["SUPER", "CTRL", "V"],
            altKeys: ["SUPER + ALT + V"],
            title: "CTRL + V · Portapapeles de Imágenes",
            desc: "Abre directamente la galería de capturas e imágenes copiadas en el portapapeles.",
            ipc: "toggleImagesClipboard"
        },
        {
            cat: "multimedia",
            keys: ["SUPER", "."],
            altKeys: ["SUPER + ;"],
            title: ". · Selector de Emojis y Símbolos",
            desc: "Abre el catálogo de emojis, flechas y símbolos integrado en Nimbo.",
            ipc: "toggleEmojis"
        },
        {
            cat: "multimedia",
            keys: ["SUPER", "SHIFT", "C"],
            altKeys: [],
            title: "SHIFT + C · Color Picker (Hyprpicker)",
            desc: "Copia el código hexadecimal del píxel seleccionado en pantalla al portapapeles.",
            cmd: "hyprpicker -a"
        },
        {
            cat: "multimedia",
            keys: ["XF86AudioRaise/Lower"],
            altKeys: ["SUPER + CTRL + M (Mute)"],
            title: "Volumen PipeWire y Silencio",
            desc: "Sube/baja volumen en pasos de 5% o silencia al instante con SUPER + CTRL + M.",
            ipc: "toggleSound"
        },
        {
            cat: "multimedia",
            keys: ["CTRL", "SUPER", "K / J"],
            altKeys: ["XF86MonBrightness"],
            title: "Brillo de Pantalla (+5% / -5%)",
            desc: "Controla el brillo sin teclas multimedia usando CTRL + SUPER + K (subir) o J (bajar).",
            ipc: "brightnessUp"
        },
        {
            cat: "multimedia",
            keys: ["CTRL", "SUPER", "Espacio"],
            altKeys: ["CTRL + SUPER + - / +"],
            title: "Reproducción Multimedia MPRIS",
            desc: "Pausa/reanuda la pista activa o salta a la canción anterior (-) y siguiente (+).",
            ipc: "mediaPlayPause"
        },
        {
            cat: "multimedia",
            keys: ["SUPER", "L"],
            altKeys: ["SUPER + SHIFT + X"],
            title: "L · Bloquear Sesión (Nimbo Lock)",
            desc: "Bloquea inmediatamente la sesión gráfica con Nimbo Lock (Wayland + PAM).",
            ipc: "lockSession"
        }
    ]

    readonly property var allKeybinds: {
        const base = builtInKeybinds || [];
        const customs = (theme && theme.customKeybindsList) ? theme.customKeybindsList : [];
        const out = [];
        for (let i = 0; i < base.length; i++) {
            if (base[i]) out.push(base[i]);
        }
        for (let j = 0; j < customs.length; j++) {
            const c = customs[j];
            if (!c) continue;
            out.push({
                isCustom: true,
                customIndex: (c.customIndex !== undefined) ? c.customIndex : j,
                cat: "custom",
                combo: c.combo || ((c.keys || []).join(" + ")),
                keys: c.keys || [],
                altKeys: c.altKeys || [],
                title: c.title || c.ipc || c.cmd || "Atajo personalizado",
                desc: c.desc || "",
                ipc: c.ipc || "",
                cmd: c.cmd || ""
            });
        }
        return out;
    }

    function keyNameFromEvent(event) {
        if (!event) return "";
        const k = event.key;
        if (k === Qt.Key_Super_L || k === Qt.Key_Super_R || k === Qt.Key_Meta
            || k === Qt.Key_Control || k === Qt.Key_Shift || k === Qt.Key_Alt
            || k === Qt.Key_AltGr || k === Qt.Key_CapsLock || k === Qt.Key_NumLock
            || k === Qt.Key_ScrollLock || k === Qt.Key_Menu
            || k === Qt.Key_Hyper_L || k === Qt.Key_Hyper_R || k === Qt.Key_unknown) {
            return "";
        }
        if (k >= Qt.Key_A && k <= Qt.Key_Z) {
            return String.fromCharCode(65 + (k - Qt.Key_A));
        }
        if (k >= Qt.Key_0 && k <= Qt.Key_9) {
            return String(k - Qt.Key_0);
        }
        if (k >= Qt.Key_F1 && k <= Qt.Key_F24) {
            return "F" + (k - Qt.Key_F1 + 1);
        }
        if (k === Qt.Key_Space) return "Space";
        if (k === Qt.Key_Return) return "Return";
        if (k === Qt.Key_Enter) return "KP_Enter";
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) return "Tab";
        if (k === Qt.Key_Backspace) return "BackSpace";
        if (k === Qt.Key_Delete) return "Delete";
        if (k === Qt.Key_Insert) return "Insert";
        if (k === Qt.Key_Home) return "Home";
        if (k === Qt.Key_End) return "End";
        if (k === Qt.Key_PageUp) return "Page_Up";
        if (k === Qt.Key_PageDown) return "Page_Down";
        if (k === Qt.Key_Left) return "Left";
        if (k === Qt.Key_Right) return "Right";
        if (k === Qt.Key_Up) return "Up";
        if (k === Qt.Key_Down) return "Down";
        if (k === Qt.Key_Print) return "Print";
        if (k === Qt.Key_Period) return "Period";
        if (k === Qt.Key_Comma) return "Comma";
        if (k === Qt.Key_Slash || k === Qt.Key_Question) return "Slash";
        if (k === Qt.Key_Backslash || k === Qt.Key_Bar) return "Backslash";
        if (k === Qt.Key_Semicolon || k === Qt.Key_Colon) return "Semicolon";
        if (k === Qt.Key_Minus || k === Qt.Key_Underscore) return "Minus";
        if (k === Qt.Key_Equal) return "Equal";
        if (k === Qt.Key_Plus) return "Plus";
        if (k === Qt.Key_BracketLeft || k === Qt.Key_BraceLeft) return "BracketLeft";
        if (k === Qt.Key_BracketRight || k === Qt.Key_BraceRight) return "BracketRight";
        if (k === Qt.Key_QuoteLeft || k === Qt.Key_AsciiTilde) return "Grave";
        if (k === Qt.Key_Apostrophe || k === Qt.Key_QuoteDbl) return "Apostrophe";
        const txt = String(event.text || "").trim();
        if (txt.length === 1 && txt !== "|" && txt !== ";" && txt !== "+") {
            return txt.toUpperCase();
        }
        return "";
    }

    function buildComboFromEvent(event) {
        const mainKey = keyNameFromEvent(event);
        if (!mainKey) return "";
        const mods = [];
        if (event.modifiers & Qt.MetaModifier) mods.push("SUPER");
        if (event.modifiers & Qt.ControlModifier) mods.push("CTRL");
        if (event.modifiers & Qt.AltModifier) mods.push("ALT");
        if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT");
        mods.push(mainKey);
        return mods.join(" + ");
    }

    function canonicalKeyToken(tok) {
        const t = String(tok || "").trim().toUpperCase();
        if (!t) return "";
        if (t === "CONTROL") return "CTRL";
        if (t === "MOD4" || t === "META") return "SUPER";
        if (t === "ESPACIO") return "SPACE";
        if (t === "ESC") return "ESCAPE";
        if (t === ".") return "PERIOD";
        if (t === ",") return "COMMA";
        if (t === "/") return "SLASH";
        if (t === "\\") return "BACKSLASH";
        if (t === ";") return "SEMICOLON";
        if (t === "-") return "MINUS";
        if (t === "+") return "PLUS";
        if (t === "[") return "BRACKETLEFT";
        if (t === "]") return "BRACKETRIGHT";
        if (t === "´" || t === "`") return "GRAVE";
        if (t === "ENTER" || t === "KP_ENTER") return "RETURN";
        return t;
    }

    function normalizeComboSignature(comboOrParts) {
        let parts = [];
        if (Array.isArray(comboOrParts)) {
            parts = comboOrParts.slice();
        } else {
            let s = String(comboOrParts || "").trim();
            if (!s) return "";
            const low = s.toLowerCase();
            if (low.indexOf("clic") !== -1 || low.indexOf("click") !== -1 || low.indexOf("rueda") !== -1 || low.indexOf("soltar") !== -1) {
                return "";
            }
            s = s.replace(/\s*\([^)]*\)\s*$/, "").trim();
            if (s.indexOf(" + ") !== -1) {
                parts = s.split(/\s+\+\s+/);
            } else {
                parts = s.split("+");
            }
        }
        const mods = [];
        const keys = [];
        for (let i = 0; i < parts.length; i++) {
            const c = canonicalKeyToken(parts[i]);
            if (!c) continue;
            if (c === "SUPER" || c === "CTRL" || c === "ALT" || c === "SHIFT") {
                if (mods.indexOf(c) === -1) mods.push(c);
            } else {
                keys.push(c);
            }
        }
        if (keys.length === 0) return "";
        mods.sort();
        return mods.concat(keys).join("+");
    }

    readonly property var recorderCollision: {
        const sig = normalizeComboSignature(recordedCombo);
        if (!sig) return null;
        const customs = (theme && theme.customKeybindsList) ? theme.customKeybindsList : [];
        for (let i = 0; i < customs.length; i++) {
            const c = customs[i];
            if (!c) continue;
            if (normalizeComboSignature(c.keys || c.combo) === sig) {
                return { source: "custom", title: c.title || c.combo, combo: c.combo };
            }
        }
        const built = builtInKeybinds || [];
        for (let j = 0; j < built.length; j++) {
            const b = built[j];
            if (!b) continue;
            if (normalizeComboSignature(b.keys) === sig) {
                return { source: "builtin", title: b.title, combo: (b.keys || []).join(" + ") };
            }
            const alts = b.altKeys || [];
            for (let k = 0; k < alts.length; k++) {
                if (normalizeComboSignature(alts[k]) === sig) {
                    return { source: "builtin", title: b.title, combo: alts[k] };
                }
            }
        }
        return null;
    }

    readonly property var filteredKeybinds: {
        const list = allKeybinds || [];
        const cat = activeCategory || "all";
        const q = (searchQuery || "").trim().toLowerCase();
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            if (cat !== "all" && it.cat !== cat) continue;
            if (q.length > 0) {
                const hay = (it.title + " " + it.desc + " " + (it.combo || "") + " " + (it.ipc || "") + " " + (it.cmd || "") + " " + (it.keys || []).join(" ") + " " + (it.altKeys || []).join(" ")).toLowerCase();
                if (hay.indexOf(q) === -1) continue;
            }
            out.push(it);
        }
        return out;
    }

    function showTriggerFeedback(label) {
        lastTriggeredLabel = label;
        feedbackClearTimer.restart();
    }

    function triggerKeybindItem(item) {
        if (!item) return;
        if (item.ipc) {
            if (item.ipc === "toggleLauncher") theme.toggleOverlay("launcher");
            else if (item.ipc === "toggleControlCenter") theme.toggleOverlay("control");
            else if (item.ipc === "toggleSettings") theme.toggleOverlay("settings");
            else if (item.ipc === "toggleNotifications") theme.toggleOverlay("sub_notifications");
            else if (item.ipc === "toggleDnd") {
                theme.toggleDnd();
                showTriggerFeedback("No Molestar: " + (theme.dndEnabled ? "ACTIVADO" : "Desactivado"));
            } else if (item.ipc === "clearNotifications") {
                theme.clearAllNotifications();
                showTriggerFeedback("Bandeja de notificaciones limpia");
            } else if (item.ipc === "togglePerformance") theme.toggleOverlay("performance");
            else if (item.ipc === "toggleCalendar") theme.toggleOverlay("sub_calendar");
            else if (item.ipc === "toggleClock") theme.toggleOverlay("sub_clock");
            else if (item.ipc === "toggleWifi") theme.toggleOverlay("sub_wifi");
            else if (item.ipc === "toggleBluetooth") theme.toggleOverlay("sub_bluetooth");
            else if (item.ipc === "toggleSound") theme.toggleOverlay("sub_sound");
            else if (item.ipc === "togglePower") theme.toggleOverlay("sub_battery");
            else if (item.ipc === "toggleFans") theme.toggleFansOverlay();
            else if (item.ipc === "toggleKeyboard") theme.toggleOverlay("sub_keyboard");
            else if (item.ipc === "switchKeyboardLayout") {
                theme.switchKeyboardLayout();
                showTriggerFeedback("Idioma de teclado: " + theme.kbShortLabel);
            } else if (item.ipc === "toggleScreenshot") theme.openScreenshot("region");
            else if (item.ipc === "screenshotWindow") theme.openScreenshot("window");
            else if (item.ipc === "screenshotFull") theme.openScreenshot("full");
            else if (item.ipc === "screenshotVideo") theme.openScreenshot("video");
            else if (item.ipc === "toggleClipboard") theme.openPicker("text");
            else if (item.ipc === "toggleImagesClipboard") theme.openPicker("images");
            else if (item.ipc === "toggleEmojis") theme.openPicker("emoji");
            else if (item.ipc === "toggleKeybinds") theme.toggleOverlay("keybinds");
            else if (item.ipc === "toggleOverview") theme.toggleOverlay("overview");
            else if (item.ipc === "closeAll") theme.activeOverlay = "none";
            else if (item.ipc === "toggleWallpapers") theme.toggleOverlay("wallpapers");
            else if (item.ipc === "nextWallpaper") {
                theme.applyRelativeWallpaper(1);
                showTriggerFeedback("Fondo siguiente aplicado");
            } else if (item.ipc === "prevWallpaper") {
                theme.applyRelativeWallpaper(-1);
                showTriggerFeedback("Fondo anterior aplicado");
            } else if (item.ipc === "toggleWallpaperPause") {
                theme.waywallenTogglePause();
                showTriggerFeedback("Reproducción de fondo alternada");
            } else if (item.ipc === "reloadConfig") {
                theme.loadNimboConfig();
                showTriggerFeedback("Configuración Nimbo recargada");
            } else if (item.ipc === "nextDot") {
                theme.stepDot(1);
                showTriggerFeedback("Punto de ventana siguiente");
            } else if (item.ipc === "nextDesktop") {
                theme.navigateDesktop(1);
                showTriggerFeedback("Escritorio siguiente");
            } else if (item.ipc === "moveWindowNextDesktop") {
                theme.moveActiveWindowToDesktop(1);
                showTriggerFeedback("Ventana movida al siguiente escritorio");
            } else if (item.ipc === "toggleTheme") {
                theme.toggleTheme();
                showTriggerFeedback("Tema cambiado a " + (theme.isDark ? "Oscuro" : "Claro"));
            } else if (item.ipc === "cycleBarPosition") {
                theme.cyclePosition();
                showTriggerFeedback("Posición de barra: " + theme.barPosition);
            } else if (item.ipc === "toggleAutoHide") {
                theme.toggleAutoHide();
                showTriggerFeedback("Barra: " + (theme.barBehavior === "autohide" ? "Auto-ocultar" : "Siempre visible"));
            } else if (item.ipc === "toggleNightLight") {
                theme.toggleNightLight();
                showTriggerFeedback("Luz nocturna: " + (theme.nightLightActive ? "ACTIVADA" : "Desactivada"));
            } else if (item.ipc === "toggleCaffeine") {
                theme.toggleCaffeine();
                showTriggerFeedback("Modo Cafeína: " + (theme.caffeineActive ? "ACTIVADO" : "Desactivado"));
            } else if (item.ipc === "toggleScreenFrame") {
                theme.toggleScreenFrame();
                showTriggerFeedback("Marco de pantalla: " + (theme.screenFrameEnabled ? "ACTIVADO" : "Desactivado"));
            } else if (item.ipc === "mediaPlayPause") {
                theme.mediaToggle();
                showTriggerFeedback("MPRIS Play / Pausa enviado");
            } else if (item.ipc === "brightnessUp") {
                theme.stepBrightness(5);
                showTriggerFeedback("Brillo: " + theme.brightnessPct + "%");
            } else if (item.ipc === "lockSession") {
                theme.lockSession();
            } else if (item.ipc === "launchSlot" && item.ipcArg) {
                theme.activeOverlay = "none";
                theme.activateOrLaunchSlot(item.ipcArg, false);
            } else if (item.ipc === "toggleSuperDesktop") {
                theme.toggleSuperDesktop(item.ipcArg || "special");
            } else {
                const ipcParts = String(item.ipc).trim().split(/\s+/);
                if (ipcParts.length > 0 && ipcParts[0].length > 0) {
                    theme.activeOverlay = "none";
                    Quickshell.execDetached(["quickshell", "ipc", "--any-display", "-c", "nimbo", "call", "nimbo"].concat(ipcParts));
                }
            }
        } else if (item.hyprEval && item.hyprEval.length > 0) {
            theme.activeOverlay = "none";
            Quickshell.execDetached(["hyprctl", "eval", item.hyprEval]);
        } else if (item.cmd && item.cmd.length > 0) {
            theme.activeOverlay = "none";
            Quickshell.execDetached(["sh", "-c", item.cmd]);
        }
    }

    function stepCategory(delta) {
        const list = categories || [];
        let idx = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === activeCategory) {
                idx = i;
                break;
            }
        }
        const nextIdx = ((idx + delta) % list.length + list.length) % list.length;
        activeCategory = list[nextIdx].id;
        selectedIndex = 0;
        kbFlick.contentY = 0;
    }

    Item {
        id: kbCardRoot
        anchors.fill: parent
        focus: true

        readonly property int bubbleOverflow: 36

        readonly property int activeCatIndex: {
            const list = kbModal.categories;
            for (let i = 0; i < list.length; i++) {
                if (list[i].id === kbModal.activeCategory) return i;
            }
            return 0;
        }

        readonly property string activeCatIcon: kbModal.categories[activeCatIndex].icon
        readonly property real targetNotchX: kbTopDockWrap.x + activeCatIndex * (kbTopDockWrap.itemW + kbTopDockWrap.itemSpacing) + kbTopDockWrap.itemW * 0.5

        property real animNotchX: targetNotchX
        Behavior on animNotchX {
            NumberAnimation { duration: 390; easing.type: Easing.OutCubic }
        }

        property real cradleDepth: 1.0
        property real bubbleLift: 1.0
        property real bubbleScale: 1.0
        property real bubbleIconScale: 1.0

        function triggerMorph() {
            kbNotchMorphAnim.restart();
        }

        SequentialAnimation {
            id: kbNotchMorphAnim

            ParallelAnimation {
                NumberAnimation { target: kbCardRoot; property: "bubbleLift"; to: -0.12; duration: 115; easing.type: Easing.InQuad }
                NumberAnimation { target: kbCardRoot; property: "bubbleScale"; to: 0.22; duration: 115; easing.type: Easing.InQuad }
                NumberAnimation { target: kbCardRoot; property: "cradleDepth"; to: -0.42; duration: 125; easing.type: Easing.InQuad }
                NumberAnimation { target: kbCardRoot; property: "bubbleIconScale"; to: 0.0; duration: 85; easing.type: Easing.InQuad }
            }

            ParallelAnimation {
                NumberAnimation { target: kbCardRoot; property: "cradleDepth"; to: 1.0; duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.45 }
                NumberAnimation { target: kbCardRoot; property: "bubbleLift"; to: 1.0; duration: 370; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                NumberAnimation { target: kbCardRoot; property: "bubbleScale"; to: 1.0; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                SequentialAnimation {
                    PauseAnimation { duration: 55 }
                    NumberAnimation { target: kbCardRoot; property: "bubbleIconScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                }
            }
        }

        onAnimNotchXChanged: kbBgCanvas.requestPaint()
        onCradleDepthChanged: kbBgCanvas.requestPaint()
        onWidthChanged: kbBgCanvas.requestPaint()
        onHeightChanged: kbBgCanvas.requestPaint()

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Keys.onPressed: event => {
            if (kbModal.isRecordingKeys) return;
            if (event.key === Qt.Key_Escape) {
                if (kbRecorderTitleInput.activeFocus || kbRecorderTargetInput.activeFocus) {
                    kbCardRoot.forceActiveFocus();
                } else if (kbSearchInput.activeFocus && kbSearchInput.text.length > 0) {
                    kbSearchInput.text = "";
                    kbCardRoot.forceActiveFocus();
                } else if (kbSearchInput.activeFocus) {
                    kbCardRoot.forceActiveFocus();
                } else {
                    kbModal.theme.activeOverlay = "none";
                }
                event.accepted = true;
            } else if (kbSearchInput.activeFocus || kbRecorderTitleInput.activeFocus || kbRecorderTargetInput.activeFocus) {
                return;
            } else if (event.key === Qt.Key_Slash || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_F)) {
                kbSearchInput.forceActiveFocus();
                event.accepted = true;
            } else {
                const count = (kbModal.filteredKeybinds || []).length;
                if (event.key === Qt.Key_Tab) {
                    kbModal.stepCategory(1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Backtab) {
                    kbModal.stepCategory(-1);
                    event.accepted = true;
                } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_8) {
                    const cIdx = event.key - Qt.Key_1;
                    if (cIdx >= 0 && cIdx < kbModal.categories.length) {
                        kbModal.activeCategory = kbModal.categories[cIdx].id;
                        kbModal.selectedIndex = 0;
                        kbFlick.contentY = 0;
                    }
                    event.accepted = true;
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
                    if (count > 0) {
                        kbModal.selectedIndex = Math.min(count - 1, kbModal.selectedIndex + 2);
                        const rowY = Math.floor(kbModal.selectedIndex / 2) * 82;
                        if (rowY + 82 > kbFlick.contentY + kbFlick.height) {
                            kbFlick.contentY = Math.min(Math.max(0, kbFlick.contentHeight - kbFlick.height), rowY - kbFlick.height + 110);
                        }
                    }
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
                    if (count > 0) {
                        kbModal.selectedIndex = Math.max(0, kbModal.selectedIndex - 2);
                        const rowY = Math.floor(kbModal.selectedIndex / 2) * 82;
                        if (rowY < kbFlick.contentY) {
                            kbFlick.contentY = Math.max(0, rowY - 12);
                        }
                    }
                    event.accepted = true;
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                    if (count > 0) kbModal.selectedIndex = Math.min(count - 1, kbModal.selectedIndex + 1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                    if (count > 0) kbModal.selectedIndex = Math.max(0, kbModal.selectedIndex - 1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (count > 0 && kbModal.selectedIndex >= 0 && kbModal.selectedIndex < count) {
                        kbModal.triggerKeybindItem(kbModal.filteredKeybinds[kbModal.selectedIndex]);
                    }
                    event.accepted = true;
                }
            }
        }

        // Lienzo orgánico con cráter Bézier cóncavo en el borde superior
        NimboWaveVessel {
            id: kbBgCanvas
            anchors.fill: parent
            theme: kbModal.theme
            vesselActive: kbModal.isOpen
            continuousBreathing: true
            mode: "card"
            edgeOffset: kbCardRoot.bubbleOverflow
            cornerRadius: 24.0
            hasCrater: Math.abs(kbCardRoot.cradleDepth * 32) > 0.1
            notchCenter: kbCardRoot.animNotchX
            cradleDepth: kbCardRoot.cradleDepth
            maxCraterDepth: 32.0
            craterHalfSpan: 54.0
            fillColor: kbModal.theme.surfaceBar
            strokeColor: kbModal.theme.borderSubtle
        }

        // Burbuja circular flotante de la categoría activa de atajos
        Rectangle {
            id: kbFloatingBubble
            width: 48
            height: 48
            radius: 24
            x: kbCardRoot.animNotchX - width * 0.5
            y: (kbCardRoot.bubbleOverflow - 6) - kbCardRoot.bubbleLift * 18
            scale: kbCardRoot.bubbleScale
            color: kbModal.theme.accent
            border.color: kbModal.theme.accentLight
            border.width: 1
            z: 5

            NimboIcon {
                anchors.centerIn: parent
                name: kbCardRoot.activeCatIcon
                iconSize: 20
                iconColor: kbModal.theme.pureWhite
                scale: kbCardRoot.bubbleIconScale
            }
        }

        // Dock superior de las 8 categorías de atajos (100% colineal con el cráter Bézier)
        Item {
            id: kbTopDockWrap
            readonly property int itemW: 78
            readonly property int itemSpacing: 6
            readonly property int totalW: kbModal.categories.length * itemW + (kbModal.categories.length - 1) * itemSpacing
            x: Math.round((parent.width - totalW) * 0.5)
            y: kbCardRoot.bubbleOverflow
            width: totalW
            height: 56
            z: 6

            Row {
                anchors.fill: parent
                spacing: kbTopDockWrap.itemSpacing

                Repeater {
                    model: kbModal.categories
                    delegate: Item {
                        readonly property bool isSelected: index === kbCardRoot.activeCatIndex
                        width: kbTopDockWrap.itemW
                        height: 56

                        Column {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: isSelected ? 10 : 0
                            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                            spacing: 4

                            NimboIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: modelData.icon
                                iconSize: 16
                                opacity: isSelected ? 0.0 : 1.0
                                scale: isSelected ? 0.4 : (kbCatDockMouse.containsMouse ? 1.14 : 1.0)
                                iconColor: kbCatDockMouse.containsMouse ? kbModal.theme.textPrimary : kbModal.theme.textSecondary
                                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: kbTopDockWrap.itemW - 4
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: modelData.label
                                color: isSelected
                                    ? kbModal.theme.accent
                                    : (kbCatDockMouse.containsMouse ? kbModal.theme.textPrimary : kbModal.theme.textSecondary)
                                font.family: kbModal.theme.fontUI
                                font.pixelSize: 10
                                font.weight: isSelected ? Font.Bold : Font.Medium
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 4
                                height: 4
                                radius: 2
                                color: kbModal.theme.accent
                                opacity: isSelected ? 1.0 : (kbCatDockMouse.containsMouse ? 0.45 : 0.0)
                                Behavior on opacity { NumberAnimation { duration: 150 } }
                            }
                        }

                        MouseArea {
                            id: kbCatDockMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                kbModal.activeCategory = modelData.id;
                                kbModal.selectedIndex = 0;
                                kbFlick.contentY = 0;
                            }
                        }
                    }
                }
            }
        }

        Column {
            anchors.top: parent.top
            anchors.topMargin: kbCardRoot.bubbleOverflow + 62
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 22
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 28
            anchors.rightMargin: 28
            spacing: 14

            // =================================================================
            // 1. ENCABEZADO SUPERIOR + BUSCADOR MINIMALISTA + CERRAR
            // =================================================================
            Item {
                width: parent.width
                height: 44

                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Row {
                        spacing: 10

                        NimboIcon {
                            name: "keyboard"
                            iconSize: 17
                            iconColor: kbModal.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Guía de Atajos de Nimbo"
                            color: kbModal.theme.textPrimary
                            font.family: kbModal.theme.fontBrand
                            font.pixelSize: 18
                            font.weight: Font.ExtraBold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "·  " + (kbModal.filteredKeybinds ? kbModal.filteredKeybinds.length : 0) + " atajos"
                            color: kbModal.theme.accent
                            font.family: kbModal.theme.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            visible: kbModal.lastTriggeredLabel.length > 0
                            text: "● " + kbModal.lastTriggeredLabel
                            color: kbModal.theme.accent
                            font.family: kbModal.theme.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        text: "Flechas / Tab (1..8) para navegar  ·  Pulsa cualquier fila o Enter para ejecutar su acción"
                        color: kbModal.theme.textSecondary
                        font.family: kbModal.theme.fontUI
                        font.pixelSize: 11
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    // Botón Grabar Atajo Personalizado
                    Rectangle {
                        height: 30
                        width: recHeaderRow.implicitWidth + 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbModal.recorderExpanded
                            ? kbModal.theme.accent
                            : (recHeaderBtnMouse.containsMouse ? Qt.alpha(kbModal.theme.accent, 0.16) : kbModal.theme.surfaceElevated)
                        border.width: 1
                        border.color: (kbModal.recorderExpanded || recHeaderBtnMouse.containsMouse)
                            ? kbModal.theme.accent
                            : kbModal.theme.borderSubtle
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Row {
                            id: recHeaderRow
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: kbModal.recorderExpanded ? "close" : "plus"
                                iconSize: 12
                                iconColor: kbModal.recorderExpanded ? kbModal.theme.pureWhite : kbModal.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: kbModal.recorderExpanded ? "Cerrar Grabador" : "Grabar Atajo"
                                color: kbModal.recorderExpanded ? kbModal.theme.pureWhite : kbModal.theme.textPrimary
                                font.family: kbModal.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: recHeaderBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                kbModal.recorderExpanded = !kbModal.recorderExpanded;
                                if (!kbModal.recorderExpanded) {
                                    kbModal.isRecordingKeys = false;
                                    kbCardRoot.forceActiveFocus();
                                } else {
                                    kbModal.isRecordingKeys = true;
                                    kbRecorderBox.forceActiveFocus();
                                }
                            }
                        }
                    }

                    // Buscador minimalista con línea inferior de 1px
                    Item {
                        width: 204
                        height: 32
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            anchors.fill: parent
                            spacing: 8

                            NimboIcon {
                                name: "search"
                                iconSize: 14
                                iconColor: kbSearchInput.activeFocus ? kbModal.theme.accent : kbModal.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item {
                                width: parent.width - 24
                                height: parent.height

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: kbSearchInput.text.length === 0
                                    text: "Buscar tecla o acción (/)"
                                    color: kbModal.theme.textSecondary
                                    font.family: kbModal.theme.fontUI
                                    font.pixelSize: 12
                                }

                                TextInput {
                                    id: kbSearchInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: kbModal.theme.textPrimary
                                    font.family: kbModal.theme.fontUI
                                    font.pixelSize: 12
                                    clip: true
                                    onTextChanged: {
                                        kbModal.searchQuery = text;
                                        kbModal.selectedIndex = 0;
                                        kbFlick.contentY = 0;
                                    }
                                    Keys.onReturnPressed: {
                                        kbCardRoot.forceActiveFocus();
                                        if ((kbModal.filteredKeybinds || []).length > 0) {
                                            kbModal.triggerKeybindItem(kbModal.filteredKeybinds[0]);
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: kbSearchInput.activeFocus ? 1.5 : 1
                            color: kbSearchInput.activeFocus ? kbModal.theme.accent : kbModal.theme.borderSubtle
                        }
                    }

                    // Acción Cerrar libre
                    Item {
                        width: 28
                        height: 28
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "close"
                            iconSize: 15
                            iconColor: closeKbMouse.containsMouse ? kbModal.theme.accent : kbModal.theme.textSecondary
                        }

                        MouseArea {
                            id: closeKbMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: kbModal.theme.activeOverlay = "none"
                        }
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: kbModal.theme.borderSubtle
                }
            }

            // =================================================================
            // 2. MAPA ERGONÓMICO EN 3 COLUMNAS LIMPIAS SIN CAJAS BENTO
            // =================================================================
            Row {
                width: parent.width
                height: 40
                spacing: 0

                Repeater {
                    model: [
                        {
                            badge: "MANO IZQUIERDA",
                            title: "QWER · ASDF · ZXCV",
                            sub: "F/Z Enfocar 1 App (UI) · Q Cerrar · W Fondos · E Archivos · R Rendimiento · A Apps"
                        },
                        {
                            badge: "MANO DERECHA",
                            title: "HJKL · IOP · NM.",
                            sub: "HJKL Navegar · Y Divisor · I Ajustes · O Calendario/Clima · P Control · N Avisos"
                        },
                        {
                            badge: "MODIFICADORES",
                            title: "SUPER · +SHIFT · +ALT · +CTRL",
                            sub: "SUPER = Acción/Enfoque UI · +SHIFT = Mover/Total · +ALT = Subpaneles/Tamaño"
                        }
                    ]
                    delegate: Item {
                        width: parent.width / 3
                        height: 40

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: index === 0 ? 0 : 14
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                spacing: 6

                                Rectangle {
                                    width: 4; height: 4; radius: 2
                                    color: kbModal.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: modelData.badge + " · " + modelData.title
                                    color: kbModal.theme.textPrimary
                                    font.family: kbModal.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Text {
                                width: parent.width
                                text: modelData.sub
                                color: kbModal.theme.textSecondary
                                font.family: kbModal.theme.fontUI
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            visible: index < 2
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 28
                            color: kbModal.theme.borderSubtle
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: kbModal.theme.borderSubtle
            }

            // =================================================================
            // 2.5 PANEL INLINE: GRABAR ATAJO PERSONALIZADO
            // =================================================================
            Rectangle {
                id: kbRecorderPanel
                visible: kbModal.recorderExpanded
                width: parent.width
                implicitHeight: kbRecorderCol.implicitHeight + 24
                height: implicitHeight
                radius: 14
                color: kbModal.theme.surfaceElevated
                border.width: 1
                border.color: kbModal.isRecordingKeys
                    ? kbModal.theme.accent
                    : (kbModal.recorderCollision !== null ? kbModal.theme.statusDanger : kbModal.theme.borderSubtle)

                Column {
                    id: kbRecorderCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 10

                    // Fila superior: Título de panel + Badge de colisión + Cerrar
                    Item {
                        width: parent.width
                        height: 24

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            NimboIcon {
                                name: "sparkles"
                                iconSize: 13
                                iconColor: kbModal.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Grabar Atajo Personalizado"
                                color: kbModal.theme.textPrimary
                                font.family: kbModal.theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.ExtraBold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            // Badge visual de advertencia si hay colisión
                            Rectangle {
                                visible: kbModal.recorderCollision !== null
                                height: 20
                                width: Math.min(360, collisionWarnTxt.implicitWidth + 16)
                                radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.alpha(kbModal.theme.statusDanger, 0.14)
                                border.width: 1
                                border.color: kbModal.theme.statusDanger

                                Text {
                                    id: collisionWarnTxt
                                    anchors.centerIn: parent
                                    width: parent.width - 14
                                    elide: Text.ElideRight
                                    text: kbModal.recorderCollision
                                        ? ("⚠ Colisión (" + (kbModal.recorderCollision.source === "custom" ? "USER" : "Nimbo") + "): " + kbModal.recorderCollision.title)
                                        : ""
                                    color: kbModal.theme.statusDanger
                                    font.family: kbModal.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        Rectangle {
                            width: 24
                            height: 24
                            radius: 7
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            color: recCloseMouse.containsMouse ? kbModal.theme.surfaceCard : "transparent"

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "close"
                                iconSize: 12
                                iconColor: recCloseMouse.containsMouse ? kbModal.theme.accent : kbModal.theme.textSecondary
                            }

                            MouseArea {
                                id: recCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    kbModal.isRecordingKeys = false;
                                    kbModal.recorderExpanded = false;
                                    kbCardRoot.forceActiveFocus();
                                }
                            }
                        }
                    }

                    // Fila media: Caja grabadora + Título + Selector de tipo (IPC Nimbo / Comando Shell)
                    Row {
                        width: parent.width
                        spacing: 10

                        // Caja grabadora de teclado interactiva
                        FocusScope {
                            id: kbRecorderBox
                            width: Math.max(240, parent.width * 0.36)
                            height: 36

                            onActiveFocusChanged: {
                                if (!activeFocus) kbModal.isRecordingKeys = false;
                            }

                            Keys.onPressed: event => {
                                if (!kbModal.isRecordingKeys) return;
                                if (event.key === Qt.Key_Escape) {
                                    kbModal.isRecordingKeys = false;
                                    kbCardRoot.forceActiveFocus();
                                    event.accepted = true;
                                    return;
                                }
                                const built = kbModal.buildComboFromEvent(event);
                                if (built.length > 0) {
                                    kbModal.recordedCombo = built;
                                    kbModal.isRecordingKeys = false;
                                    kbCardRoot.forceActiveFocus();
                                }
                                event.accepted = true;
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 9
                                color: kbModal.isRecordingKeys
                                    ? Qt.alpha(kbModal.theme.accent, 0.14)
                                    : kbModal.theme.surfaceBase
                                border.width: kbModal.isRecordingKeys ? 1.5 : 1
                                border.color: kbModal.isRecordingKeys
                                    ? kbModal.theme.accent
                                    : (kbRecorderBoxMouse.containsMouse ? kbModal.theme.accent : kbModal.theme.borderSubtle)

                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.right: recClearComboBtn.visible ? recClearComboBtn.left : parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    clip: true

                                    Text {
                                        visible: kbModal.isRecordingKeys || kbModal.recordedCombo.length === 0
                                        text: kbModal.isRecordingKeys
                                            ? "Pulsa combinación... (Esc cancela)"
                                            : "Clic para grabar teclas..."
                                        color: kbModal.isRecordingKeys ? kbModal.theme.accent : kbModal.theme.textSecondary
                                        font.family: kbModal.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: kbModal.isRecordingKeys ? Font.Bold : Font.Medium
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Repeater {
                                        model: (!kbModal.isRecordingKeys && kbModal.recordedCombo.length > 0)
                                            ? kbModal.recordedCombo.split(" + ")
                                            : []
                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool isMod: modelData === "SUPER" || modelData === "CTRL" || modelData === "ALT" || modelData === "SHIFT"
                                            readonly property bool isSuper: modelData === "SUPER"
                                            height: 22
                                            width: Math.max(22, recCapTxt.implicitWidth + 10)
                                            radius: 5
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: isSuper
                                                ? kbModal.theme.accent
                                                : (isMod ? kbModal.theme.accentSoft : kbModal.theme.surfaceElevated)
                                            border.width: 1
                                            border.color: (isSuper || isMod) ? kbModal.theme.accent : kbModal.theme.borderSubtle

                                            Text {
                                                id: recCapTxt
                                                anchors.centerIn: parent
                                                text: parent.modelData
                                                color: isSuper
                                                    ? kbModal.theme.pureWhite
                                                    : (isMod ? kbModal.theme.accent : kbModal.theme.textPrimary)
                                                font.family: kbModal.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: kbRecorderBoxMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        kbModal.isRecordingKeys = true;
                                        kbRecorderBox.forceActiveFocus();
                                    }
                                }

                                Rectangle {
                                    id: recClearComboBtn
                                    visible: !kbModal.isRecordingKeys && kbModal.recordedCombo.length > 0
                                    width: 20
                                    height: 20
                                    radius: 10
                                    anchors.right: parent.right
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    z: 2
                                    color: recClearComboMouse.containsMouse ? Qt.alpha(kbModal.theme.statusDanger, 0.16) : "transparent"

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        iconSize: 10
                                        iconColor: recClearComboMouse.containsMouse ? kbModal.theme.statusDanger : kbModal.theme.textSecondary
                                    }

                                    MouseArea {
                                        id: recClearComboMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: kbModal.recordedCombo = ""
                                    }
                                }
                            }
                        }

                        // Campo Título
                        Rectangle {
                            width: Math.max(160, parent.width - kbRecorderBox.width - recKindToggleRow.width - 20)
                            height: 36
                            radius: 9
                            color: kbModal.theme.surfaceBase
                            border.width: 1
                            border.color: kbRecorderTitleInput.activeFocus ? kbModal.theme.accent : kbModal.theme.borderSubtle

                            Text {
                                visible: kbRecorderTitleInput.text.length === 0 && !kbRecorderTitleInput.activeFocus
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Título del atajo (opcional)..."
                                color: kbModal.theme.textSecondary
                                font.family: kbModal.theme.fontUI
                                font.pixelSize: 11
                            }

                            TextInput {
                                id: kbRecorderTitleInput
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                color: kbModal.theme.textPrimary
                                font.family: kbModal.theme.fontUI
                                font.pixelSize: 11
                                clip: true
                                onTextChanged: kbModal.recorderTitle = text
                            }
                        }

                        // Selector de tipo: IPC Nimbo vs Comando Shell
                        Row {
                            id: recKindToggleRow
                            height: 36
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "ipc", label: "IPC Nimbo" },
                                    { id: "cmd", label: "Comando Shell" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool activeKind: kbModal.recorderKind === modelData.id
                                    height: 36
                                    width: recKindTxt.implicitWidth + 20
                                    radius: 9
                                    color: activeKind
                                        ? Qt.alpha(kbModal.theme.accent, 0.16)
                                        : (recKindMouse.containsMouse ? kbModal.theme.surfaceCard : kbModal.theme.surfaceBase)
                                    border.width: 1
                                    border.color: activeKind ? kbModal.theme.accent : kbModal.theme.borderSubtle

                                    Text {
                                        id: recKindTxt
                                        anchors.centerIn: parent
                                        text: parent.modelData.label
                                        color: parent.activeKind ? kbModal.theme.accent : kbModal.theme.textSecondary
                                        font.family: kbModal.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: recKindMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: kbModal.recorderKind = parent.modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Fila inferior: Campo acción/destino + Chips rápidos IPC + Guardar Atajo
                    Row {
                        width: parent.width
                        spacing: 10

                        Rectangle {
                            width: Math.max(200, parent.width - saveShortcutBtn.width - 10)
                            height: 34
                            radius: 9
                            color: kbModal.theme.surfaceBase
                            border.width: 1
                            border.color: kbRecorderTargetInput.activeFocus ? kbModal.theme.accent : kbModal.theme.borderSubtle

                            Text {
                                visible: kbRecorderTargetInput.text.length === 0 && !kbRecorderTargetInput.activeFocus
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: kbModal.recorderKind === "ipc"
                                    ? "Acción IPC Nimbo (ej. toggleLauncher, toggleScreenFrame, toggleOverview)..."
                                    : "Comando Shell (ej. nimbo-monitor, kitty, grim -g \"$(slurp)\")..."
                                color: kbModal.theme.textSecondary
                                font.family: kbModal.theme.fontMono
                                font.pixelSize: 10
                            }

                            TextInput {
                                id: kbRecorderTargetInput
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                color: kbModal.theme.textPrimary
                                font.family: kbModal.theme.fontMono
                                font.pixelSize: 11
                                clip: true
                                onTextChanged: kbModal.recorderTarget = text
                            }
                        }

                        Rectangle {
                            id: saveShortcutBtn
                            readonly property bool canSave: kbModal.recordedCombo.trim().length > 0 && kbModal.recorderTarget.trim().length > 0
                            width: saveShortcutRow.implicitWidth + 24
                            height: 34
                            radius: 9
                            color: canSave
                                ? (saveShortcutMouse.containsMouse ? kbModal.theme.accentHover : kbModal.theme.accent)
                                : kbModal.theme.surfaceBase
                            border.width: 1
                            border.color: canSave ? kbModal.theme.accent : kbModal.theme.borderSubtle
                            opacity: canSave ? 1.0 : 0.55

                            Row {
                                id: saveShortcutRow
                                anchors.centerIn: parent
                                spacing: 6

                                NimboIcon {
                                    name: "check"
                                    iconSize: 12
                                    iconColor: saveShortcutBtn.canSave ? kbModal.theme.pureWhite : kbModal.theme.textSecondary
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Guardar Atajo"
                                    color: saveShortcutBtn.canSave ? kbModal.theme.pureWhite : kbModal.theme.textSecondary
                                    font.family: kbModal.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: saveShortcutMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: saveShortcutBtn.canSave
                                cursorShape: saveShortcutBtn.canSave ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    const ok = kbModal.theme.addCustomKeybind(
                                        kbModal.recordedCombo,
                                        kbModal.recorderTitle,
                                        kbModal.recorderKind,
                                        kbModal.recorderTarget
                                    );
                                    if (ok) {
                                        const savedCombo = kbModal.recordedCombo;
                                        kbModal.recordedCombo = "";
                                        kbRecorderTitleInput.text = "";
                                        kbRecorderTargetInput.text = "";
                                        kbModal.recorderTitle = "";
                                        kbModal.recorderTarget = "";
                                        kbModal.isRecordingKeys = false;
                                        kbModal.activeCategory = "custom";
                                        kbModal.selectedIndex = 0;
                                        kbModal.showTriggerFeedback("Atajo guardado: " + savedCombo);
                                        kbCardRoot.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // Chips rápidos de acciones Nimbo IPC habituales
                    Flow {
                        width: parent.width
                        spacing: 6

                        Text {
                            text: "IPC rápidos:"
                            color: kbModal.theme.textSecondary
                            font.family: kbModal.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            height: 22
                            verticalAlignment: Text.AlignVCenter
                        }

                        Repeater {
                            model: [
                                "toggleLauncher",
                                "toggleScreenFrame",
                                "toggleOverview",
                                "toggleControlCenter",
                                "toggleSettings",
                                "toggleWallpapers",
                                "togglePerformance",
                                "toggleTheme"
                            ]
                            delegate: Rectangle {
                                required property string modelData
                                readonly property bool isChosen: kbModal.recorderKind === "ipc" && kbModal.recorderTarget.trim() === modelData
                                height: 22
                                width: ipcChipTxt.implicitWidth + 14
                                radius: 6
                                color: isChosen
                                    ? Qt.alpha(kbModal.theme.accent, 0.16)
                                    : (ipcChipMouse.containsMouse ? kbModal.theme.surfaceCard : kbModal.theme.surfaceBase)
                                border.width: 1
                                border.color: (isChosen || ipcChipMouse.containsMouse)
                                    ? kbModal.theme.accent
                                    : kbModal.theme.borderSubtle

                                Text {
                                    id: ipcChipTxt
                                    anchors.centerIn: parent
                                    text: parent.modelData
                                    color: (parent.isChosen || ipcChipMouse.containsMouse)
                                        ? kbModal.theme.accent
                                        : kbModal.theme.textSecondary
                                    font.family: kbModal.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: ipcChipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        kbModal.recorderKind = "ipc";
                                        kbRecorderTargetInput.text = parent.modelData;
                                        kbModal.recorderTarget = parent.modelData;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // 3. LISTA EN 2 COLUMNAS DE ATAJOS CON LÍNEAS DE 1PX Y PUNTO CORAL
            // =================================================================
            Flickable {
                id: kbFlick
                width: parent.width
                height: Math.max(140, parent.height - y)
                contentWidth: width
                contentHeight: kbGrid.implicitHeight + 16
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Text {
                    visible: (kbModal.filteredKeybinds || []).length === 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 28
                    text: kbModal.activeCategory === "custom"
                        ? "Aún no tienes atajos personalizados. Graba una combinación arriba para añadir el primero."
                        : "No se encontraron atajos con ese filtro."
                    color: kbModal.theme.textSecondary
                    font.family: kbModal.theme.fontUI
                    font.pixelSize: 12
                }

                Grid {
                    id: kbGrid
                    width: parent.width
                    columns: 2
                    columnSpacing: 24
                    rowSpacing: 4

                    Repeater {
                        model: kbModal.filteredKeybinds
                        delegate: Rectangle {
                            id: kbItemCard
                            readonly property bool isSelected: index === kbModal.selectedIndex
                            readonly property bool isCustomItem: Boolean(modelData.isCustom)
                            readonly property bool isInteractive: Boolean((modelData.ipc && modelData.ipc.length > 0) || (modelData.hyprEval && modelData.hyprEval.length > 0) || (modelData.cmd && modelData.cmd.length > 0))
                            width: Math.floor((kbGrid.width - 24) * 0.5)
                            height: 68
                            radius: 10
                            color: kbItemMouse.containsMouse || isSelected
                                ? kbModal.theme.surfaceElevated
                                : "transparent"
                            Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                            // Punto coral de 4px que marca el atajo seleccionado
                            Rectangle {
                                width: 4
                                height: 4
                                radius: 2
                                color: kbModal.theme.accent
                                opacity: kbItemCard.isSelected ? 1.0 : (kbItemMouse.containsMouse ? 0.5 : 0.0)
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            // Columna izquierda: Título y explicación clara
                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 18
                                anchors.right: keycapsColumn.left
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                Row {
                                    width: parent.width
                                    spacing: 6

                                    Text {
                                        width: Math.min(implicitWidth, parent.width - (kbItemCard.isCustomItem ? 44 : 0) - ((kbItemCard.isInteractive && (kbItemMouse.containsMouse || kbItemCard.isSelected)) ? 78 : 0))
                                        elide: Text.ElideRight
                                        text: modelData.title
                                        color: kbItemCard.isSelected ? kbModal.theme.accent : kbModal.theme.textPrimary
                                        font.family: kbModal.theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }

                                    Rectangle {
                                        visible: kbItemCard.isCustomItem
                                        height: 16
                                        width: userBadgeTxt.implicitWidth + 10
                                        radius: 5
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Qt.alpha(kbModal.theme.accent, 0.16)
                                        border.width: 1
                                        border.color: kbModal.theme.accent

                                        Text {
                                            id: userBadgeTxt
                                            anchors.centerIn: parent
                                            text: "USER"
                                            color: kbModal.theme.accent
                                            font.family: kbModal.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.ExtraBold
                                        }
                                    }

                                    Text {
                                        visible: kbItemCard.isInteractive && (kbItemMouse.containsMouse || kbItemCard.isSelected)
                                        text: "· Ejecutar ↵"
                                        color: kbModal.theme.accent
                                        font.family: kbModal.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: modelData.desc
                                    color: kbModal.theme.textSecondary
                                    font.family: kbModal.theme.fontUI
                                    font.pixelSize: 10
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                            }

                            // Columna derecha: Keycaps físicos (SUPER + Tecla) + alternativo
                            Column {
                                id: keycapsColumn
                                anchors.right: deleteCustomBtn.visible ? deleteCustomBtn.left : parent.right
                                anchors.rightMargin: deleteCustomBtn.visible ? 8 : 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Row {
                                    anchors.right: parent.right
                                    spacing: 4

                                    Repeater {
                                        model: modelData.keys || []
                                        delegate: Rectangle {
                                            readonly property bool isMod: modelData === "SUPER" || modelData === "CTRL" || modelData === "ALT" || modelData === "SHIFT"
                                            readonly property bool isSuper: modelData === "SUPER"
                                            height: 24
                                            width: Math.max(24, keycapTxt.implicitWidth + 12)
                                            radius: 6
                                            color: isSuper
                                                ? kbModal.theme.accent
                                                : (isMod ? kbModal.theme.accentSoft : kbModal.theme.surfaceBase)
                                            border.width: 1
                                            border.color: isSuper
                                                ? kbModal.theme.accent
                                                : (isMod ? kbModal.theme.accent : kbModal.theme.borderSubtle)

                                            Text {
                                                id: keycapTxt
                                                anchors.centerIn: parent
                                                text: modelData
                                                color: isSuper
                                                    ? kbModal.theme.pureWhite
                                                    : (isMod ? kbModal.theme.accent : kbModal.theme.textPrimary)
                                                font.family: kbModal.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: (modelData.altKeys || []).length > 0
                                    anchors.right: parent.right
                                    text: "o " + (modelData.altKeys || []).join(" · ")
                                    color: kbModal.theme.textSecondary
                                    font.family: kbModal.theme.fontMono
                                    font.pixelSize: 9
                                }
                            }

                            Rectangle {
                                id: deleteCustomBtn
                                visible: kbItemCard.isCustomItem
                                width: 26
                                height: 26
                                radius: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                z: 5
                                color: deleteCustomMouse.containsMouse
                                    ? Qt.alpha(kbModal.theme.statusDanger, 0.18)
                                    : kbModal.theme.surfaceBase
                                border.width: 1
                                border.color: deleteCustomMouse.containsMouse
                                    ? kbModal.theme.statusDanger
                                    : kbModal.theme.borderSubtle

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "trash"
                                    iconSize: 12
                                    iconColor: deleteCustomMouse.containsMouse
                                        ? kbModal.theme.statusDanger
                                        : kbModal.theme.textSecondary
                                }

                                MouseArea {
                                    id: deleteCustomMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        kbModal.theme.removeCustomKeybind(modelData.customIndex);
                                        kbModal.showTriggerFeedback("Atajo personalizado eliminado");
                                    }
                                }
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 18
                                anchors.rightMargin: 10
                                height: 1
                                color: kbItemCard.isSelected ? kbModal.theme.accent : kbModal.theme.borderSubtle
                                opacity: kbItemCard.isSelected ? 0.55 : 0.45
                            }

                            MouseArea {
                                id: kbItemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: kbItemCard.isInteractive ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onEntered: kbModal.selectedIndex = index
                                onClicked: {
                                    kbModal.selectedIndex = index;
                                    kbModal.triggerKeybindItem(modelData);
                                }
                            }
                        }
                    }
                }
            }
        }

        NimboWindowResizer {
            targetWindow: kbModal
            theme: kbModal.theme
            minWidth: 820
            minHeight: 500
            defaultWidth: 1080
            defaultHeight: 736
        }
    }
}
