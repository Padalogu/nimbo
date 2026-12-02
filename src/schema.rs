use crate::codec::json_escape;

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum SchemaKind {
    Bool,
    Int { min: i64, max: i64 },
    Float { min: f64, max: f64 },
    HexColor,
    Enum(&'static [&'static str]),
    Str,
}

impl SchemaKind {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Bool => "bool",
            Self::Int { .. } => "int",
            Self::Float { .. } => "float",
            Self::HexColor => "hex_color",
            Self::Enum(_) => "enum",
            Self::Str => "str",
        }
    }

    pub fn constraints_json(&self) -> String {
        match self {
            Self::Bool => "null".to_string(),
            Self::Int { min, max } => format!("{{\"min\":{min},\"max\":{max}}}"),
            Self::Float { min, max } => format!("{{\"min\":{min},\"max\":{max}}}"),
            Self::HexColor => "{\"format\":\"#RRGGBB\"}".to_string(),
            Self::Enum(choices) => {
                let arr = choices
                    .iter()
                    .map(|c| format!("\"{}\"", json_escape(c)))
                    .collect::<Vec<_>>()
                    .join(",");
                format!("{{\"choices\":[{arr}]}}")
            }
            Self::Str => "null".to_string(),
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub struct SchemaEntry {
    pub section: &'static str,
    pub key: &'static str,
    pub kind: SchemaKind,
    pub default: &'static str,
    pub description: &'static str,
}

impl SchemaEntry {
    pub fn scoped_id(&self) -> String {
        format!("{}.{}", self.section, self.key)
    }
}

#[macro_export]
macro_rules! define_nimbo_schema {
    (
        $(
            $section:ident {
                $(
                    $key:ident : $kind:expr => $default:literal , $desc:literal ;
                )*
            }
        )+
    ) => {
        pub const NIMBO_SCHEMA: &[$crate::schema::SchemaEntry] = &[
            $(
                $(
                    $crate::schema::SchemaEntry {
                        section: stringify!($section),
                        key: stringify!($key),
                        kind: $kind,
                        default: $default,
                        description: $desc,
                    },
                )*
            )+
        ];
    };
}

define_nimbo_schema! {
    appearance {
        theme: SchemaKind::Enum(&["dark", "light"]) => "dark", "Tema cromático base del shell (dark o light)";
        dynamic_colors: SchemaKind::Bool => "false", "Derivar acento y rampas tonales automáticamente del fondo activo";
        color_scheme: SchemaKind::Enum(&["custom", "nimbo-tinta", "nimbo-oro", "catppuccin", "tokyonight", "rose-pine", "gruvbox", "nord", "dracula", "everforest", "kanagawa", "solarized"]) => "custom", "Esquema cromático curado cuando dynamic_colors = false";
        accent: SchemaKind::HexColor => "#F52E3E", "Color de acento principal en formato #RRGGBB";
        window_radius: SchemaKind::Int { min: 0, max: 64 } => "28", "Radio de curvatura de ventanas y paneles en píxeles";
        wallpaper: SchemaKind::Str => "static:tinta", "Identificador del fondo activo (we:<id>, static:<nombre> o ruta)";
        hide_explicit: SchemaKind::Bool => "true", "Ocultar fondos marcados como +18 / explícitos en el carrusel";
        classic_wallpapers: SchemaKind::Str => "static:tinta", "Lista separada por comas de fondos favoritos/clásicos";
        explicit_wallpapers: SchemaKind::Str => "", "Lista separada por comas de fondos etiquetados manualmente como explícitos";
        fetch_logo: SchemaKind::Str => "~/.config/fastfetch/nimbo-emblem.png", "Ruta de imagen o modo de logo (os / none) para el comando compacto fetch al abrir la terminal";
        fastfetch_logo: SchemaKind::Str => "~/.config/fastfetch/nimbo-emblem.png", "Ruta de imagen o modo de logo (os / none) para el comando completo fastfetch";
    }
    bar {
        position: SchemaKind::Enum(&["bottom", "top", "left", "right"]) => "bottom", "Borde de anclaje de la barra principal";
        behavior: SchemaKind::Enum(&["always", "autohide"]) => "always", "Modo de visibilidad de la barra (siempre visible o auto-ocultar)";
        preset: SchemaKind::Enum(&["island", "sumi", "frame"]) => "island", "Preset visual de la barra y marco de pantalla (island, sumi o frame)";
        screen_frame: SchemaKind::Bool => "false", "Activar marco estético perimetral The Frame sobre el escritorio";
        screen_frame_thickness: SchemaKind::Int { min: 1, max: 24 } => "6", "Grosor en píxeles del marco perimetral The Frame (1..24)";
        island_selector: SchemaKind::Enum(&["symbol_name", "symbol", "numbers"]) => "symbol_name", "Estilo visual del selector de espacios en la isla";
        window_dots: SchemaKind::Int { min: 0, max: 20 } => "5", "Máximo de indicadores de ventanas activas por espacio";
        desktop_count: SchemaKind::Int { min: 1, max: 20 } => "1", "Número mínimo de espacios de trabajo persistentes";
        auto_create_desktop: SchemaKind::Bool => "false", "Crear automáticamente un espacio nuevo al poblar el último";
        open_app_dots: SchemaKind::Bool => "true", "Mostrar puntos de estado bajo aplicaciones abiertas";
        elevated_bubble: SchemaKind::Bool => "true", "Activar recorte curvo elevado en la burbuja central";
        clock_24h: SchemaKind::Bool => "true", "Formato de reloj de 24 horas (false usa 12h AM/PM)";
    }
    hyprland {
        layout: SchemaKind::Enum(&["dwindle", "master", "scrolling"]) => "dwindle", "Algoritmo de mosaico principal de Hyprland";
        gaps_in: SchemaKind::Int { min: 0, max: 120 } => "10", "Espaciado interno entre ventanas (px)";
        gaps_out: SchemaKind::Int { min: 0, max: 200 } => "20", "Margen exterior hacia bordes de pantalla (px)";
        gaps_workspaces: SchemaKind::Int { min: 0, max: 200 } => "20", "Separación visual entre espacios de trabajo al animar";
        border_size: SchemaKind::Int { min: 0, max: 16 } => "1", "Grosor del borde de ventana en píxeles";
        resize_on_border: SchemaKind::Bool => "true", "Permitir redimensionar ventanas arrastrando sus bordes";
        extend_border_grab_area: SchemaKind::Int { min: 0, max: 64 } => "12", "Área extendida invisible de agarre en bordes (px)";
        hover_icon_on_border: SchemaKind::Bool => "true", "Mostrar cursor de redimensión al posar sobre bordes";
        allow_tearing: SchemaKind::Bool => "false", "Permitir screen tearing de baja latencia en pantalla completa";
        no_focus_fallback: SchemaKind::Bool => "false", "Desactivar salto automático de foco al cerrar ventana";
        snap_enabled: SchemaKind::Bool => "true", "Activar acoplamiento magnético en ventanas flotantes";
        snap_window_gap: SchemaKind::Int { min: 0, max: 100 } => "10", "Distancia de imán entre ventanas flotantes (px)";
        snap_monitor_gap: SchemaKind::Int { min: 0, max: 100 } => "10", "Distancia de imán contra bordes del monitor (px)";
        snap_border_overlap: SchemaKind::Bool => "false", "Superponer bordes al acoplar ventanas flotantes";
        preserve_split: SchemaKind::Bool => "true", "Preservar dirección de partición en layout dwindle";
        smart_split: SchemaKind::Bool => "false", "Dividir dinámicamente según posición del cursor";
        smart_resizing: SchemaKind::Bool => "true", "Redimensionado inteligente sensible al cuadrante del ratón";
        force_split: SchemaKind::Int { min: 0, max: 2 } => "0", "Forzar dirección de split (0 dinámico, 1 izq/arr, 2 der/abj)";
        pseudotile: SchemaKind::Bool => "false", "Conservar tamaño flotante dentro de celdas en mosaico";
        special_scale_pct: SchemaKind::Int { min: 20, max: 100 } => "85", "Escala porcentual de ventanas en scratchpad especial";
        master_mfact_pct: SchemaKind::Int { min: 10, max: 90 } => "55", "Porcentaje de ancho de la columna maestra en layout master";
        master_orientation: SchemaKind::Enum(&["left", "right", "top", "bottom", "center"]) => "left", "Posición del área maestra en layout master";
        master_smart_resizing: SchemaKind::Bool => "true", "Redimensionado inteligente en layout master";
        master_drop_at_cursor: SchemaKind::Bool => "true", "Soltar ventanas arrastradas en la posición del cursor (master)";
        scrolling_col_width_pct: SchemaKind::Int { min: 10, max: 100 } => "50", "Ancho porcentual por columna en layout scrolling";
        scrolling_direction: SchemaKind::Enum(&["right", "left", "down", "up"]) => "right", "Dirección de avance de cinta en layout scrolling";
        scrolling_fullscreen_one: SchemaKind::Bool => "true", "Expandir columna única al 100% en layout scrolling";
        scrolling_follow_focus: SchemaKind::Bool => "true", "Desplazar cámara automáticamente siguiendo el foco";
        rounding_power_10: SchemaKind::Int { min: 10, max: 100 } => "20", "Exponente de superelipse multiplicado por 10 (20 = 2.0)";
        active_opacity_pct: SchemaKind::Int { min: 10, max: 100 } => "100", "Opacidad porcentual de la ventana enfocada";
        inactive_opacity_pct: SchemaKind::Int { min: 10, max: 100 } => "100", "Opacidad porcentual de ventanas inactivas";
        dim_inactive: SchemaKind::Bool => "false", "Atenuar luminancia de ventanas no enfocadas";
        dim_strength_pct: SchemaKind::Int { min: 0, max: 100 } => "10", "Intensidad porcentual de atenuación de inactivas";
        dim_special_pct: SchemaKind::Int { min: 0, max: 100 } => "20", "Oscurecimiento de fondo al abrir workspace especial";
        blur_enabled: SchemaKind::Bool => "true", "Activar desenfoque Kawase dual en superficies traslúcidas";
        blur_size: SchemaKind::Int { min: 1, max: 32 } => "8", "Radio de muestreo del desenfoque Kawase";
        blur_passes: SchemaKind::Int { min: 1, max: 8 } => "1", "Número de pasadas de desenfoque (1-2 óptimo para iGPU)";
        blur_xray: SchemaKind::Bool => "false", "Modo rayos-X de desenfoque en ventanas flotantes";
        blur_special: SchemaKind::Bool => "false", "Desenfocar detrás del scratchpad especial";
        blur_popups: SchemaKind::Bool => "true", "Aplicar desenfoque en menús contextuales y popups Wayland";
        blur_ignore_opacity: SchemaKind::Bool => "true", "Calcular blur ignorando multiplicador de opacidad de ventana";
        blur_new_optimizations: SchemaKind::Bool => "true", "Habilitar optimizaciones de caché de daño en blur";
        blur_noise_pct: SchemaKind::Int { min: 0, max: 100 } => "2", "Porcentaje de grano sutil antirbanding sobre el blur";
        blur_contrast_pct: SchemaKind::Int { min: 0, max: 200 } => "100", "Contraste porcentual del desenfoque";
        blur_brightness_pct: SchemaKind::Int { min: 0, max: 200 } => "100", "Brillo porcentual del desenfoque";
        blur_vibrancy_pct: SchemaKind::Int { min: 0, max: 100 } => "17", "Saturación de color (vibrancy) del desenfoque";
        shadow_enabled: SchemaKind::Bool => "true", "Renderizar sombras paralelas en ventanas";
        shadow_range: SchemaKind::Int { min: 0, max: 120 } => "0", "Alcance de sombra en píxeles (0 desactiva halo costoso)";
        shadow_render_power: SchemaKind::Int { min: 1, max: 4 } => "4", "Curva de caída de sombra (1 suave .. 4 nítida)";
        shadow_scale_pct: SchemaKind::Int { min: 0, max: 100 } => "100", "Escala porcentual del mapa de sombra";
        shadow_ignore_window: SchemaKind::Bool => "true", "Recortar sombra bajo el cuerpo interior de la ventana";
        animations_enabled: SchemaKind::Bool => "true", "Habilitar motor de animaciones del compositor";
        anim_speed_preset: SchemaKind::Enum(&["snappy", "balanced", "smooth", "instant", "custom"]) => "balanced", "Perfil global de velocidad de animaciones";
        windows_anim_style: SchemaKind::Str => "popin 80%", "Estilo de animación de apertura/cierre de ventanas";
        workspace_anim_style: SchemaKind::Str => "fade", "Estilo de transición entre espacios de trabajo";
        special_anim_style: SchemaKind::Str => "slidefadevert 20%", "Estilo de animación del scratchpad especial";
        workspace_wraparound: SchemaKind::Bool => "false", "Envolver navegación del último espacio de vuelta al primero";
        follow_mouse: SchemaKind::Int { min: 0, max: 3 } => "1", "Política de foco al mover el cursor (0 click .. 1 seguir)";
        mouse_refocus: SchemaKind::Bool => "true", "Reenfocar ventana bajo el ratón al cruzar límites";
        float_switch_override: SchemaKind::Int { min: 0, max: 2 } => "1", "Prioridad de foco entre flotantes y mosaico";
        mouse_sensitivity_pct: SchemaKind::Int { min: -100, max: 100 } => "0", "Sensibilidad del puntero (-100 .. +100)";
        mouse_accel_profile: SchemaKind::Enum(&["flat", "adaptive", "custom"]) => "flat", "Perfil libinput de aceleración del ratón";
        force_no_accel: SchemaKind::Bool => "false", "Omitir por completo curvas de aceleración del puntero";
        left_handed: SchemaKind::Bool => "false", "Invertir botones primario/secundario para personas zurdas";
        mouse_natural_scroll: SchemaKind::Bool => "false", "Desplazamiento natural invertido en rueda de ratón";
        kb_repeat_rate: SchemaKind::Int { min: 1, max: 200 } => "35", "Repeticiones de tecla por segundo al mantener pulsada";
        kb_repeat_delay: SchemaKind::Int { min: 50, max: 2000 } => "250", "Retardo inicial antes de repetir tecla (ms)";
        numlock_by_default: SchemaKind::Bool => "true", "Activar Bloq Num automáticamente al iniciar sesión";
        touchpad_natural_scroll: SchemaKind::Bool => "true", "Desplazamiento natural de dos dedos en touchpad";
        touchpad_disable_while_typing: SchemaKind::Bool => "true", "Rechazo de palma en touchpad mientras se escribe";
        touchpad_tap_to_click: SchemaKind::Bool => "true", "Toque ligero en touchpad equivale a clic";
        touchpad_tap_and_drag: SchemaKind::Bool => "true", "Doble toque sostenido permite arrastrar en touchpad";
        touchpad_clickfinger: SchemaKind::Bool => "false", "Mapear clic físico con 2/3 dedos a secundario/central";
        touchpad_scroll_factor_pct: SchemaKind::Int { min: 5, max: 300 } => "30", "Velocidad porcentual de scroll en touchpad (100 = 1.0x)";
        swipe_fingers: SchemaKind::Int { min: 3, max: 5 } => "4", "Número de dedos para gesto de cambio de espacio";
        swipe_distance: SchemaKind::Int { min: 50, max: 1200 } => "300", "Recorrido en px del gesto táctil de workspace";
        swipe_invert: SchemaKind::Bool => "true", "Invertir dirección del gesto táctil de espacios";
        swipe_forever: SchemaKind::Bool => "true", "Permitir encadenar múltiples espacios en un solo deslizamiento";
        cursor_size: SchemaKind::Int { min: 12, max: 96 } => "24", "Tamaño del tema de cursor en píxeles";
        cursor_timeout: SchemaKind::Int { min: 0, max: 300 } => "0", "Segundos de inactividad para ocultar cursor (0 nunca)";
        cursor_hide_on_key: SchemaKind::Bool => "false", "Ocultar cursor temporalmente al pulsar teclas";
        cursor_warp_on_ws: SchemaKind::Bool => "false", "Mover cursor al centro de ventana al cambiar de espacio";
        cursor_zoom_pct: SchemaKind::Int { min: 100, max: 500 } => "100", "Factor de lupa del compositor en porcentaje (100 = 1.0x)";
        groupbar_enabled: SchemaKind::Bool => "true", "Mostrar barra de pestañas en grupos de ventanas";
        groupbar_height: SchemaKind::Int { min: 8, max: 48 } => "16", "Altura en píxeles de la barra de grupos";
        groupbar_font_size: SchemaKind::Int { min: 6, max: 28 } => "10", "Tamaño tipográfico en barra de grupos";
        groupbar_gradients: SchemaKind::Bool => "true", "Usar fondos estilizados en pestañas de grupo";
        group_auto: SchemaKind::Bool => "true", "Permitir agrupación automática de ventanas";
        vrr: SchemaKind::Int { min: 0, max: 3 } => "1", "Frecuencia de refresco variable Adaptive Sync (0 off, 1 on, 2 fullscreen)";
        vfr: SchemaKind::Bool => "true", "Variable Frame Rate (omite composición en frames estáticos — vital para <8W)";
        direct_scanout: SchemaKind::Int { min: 0, max: 2 } => "0", "Direct scanout para clientes a pantalla completa";
        xwayland_zero_scaling: SchemaKind::Bool => "true", "Forzar escalado sin desenfoque en apps XWayland";
        xwayland_nearest: SchemaKind::Bool => "false", "Usar filtrado vecino más cercano en XWayland";
        animate_manual_resizes: SchemaKind::Bool => "true", "Suavizar redimensionado interactivo con el ratón";
        animate_mouse_dragging: SchemaKind::Bool => "false", "Animar geometría durante arrastre con ratón";
        focus_on_activate: SchemaKind::Bool => "false", "Dar foco a ventanas que solicitan activación urgente";
        middle_click_paste: SchemaKind::Bool => "false", "Pegar selección primaria con clic central del ratón";
        enable_swallow: SchemaKind::Bool => "false", "Ocultar terminal padre al lanzar aplicación gráfica hija";
        close_special_on_empty: SchemaKind::Bool => "true", "Cerrar vista especial automáticamente al vaciarse";
        disable_hyprland_logo: SchemaKind::Bool => "true", "Desactivar fondo y mascota por defecto de Hyprland";
        allow_workspace_cycles: SchemaKind::Bool => "true", "Permitir alternancia cíclica con workspace previous";
        back_and_forth: SchemaKind::Bool => "false", "Volver al espacio previo al pulsar el espacio ya activo";
        pass_mouse_when_bound: SchemaKind::Bool => "false", "Pasar evento de clic a ventana aunque active un bind";
        monitor_scale: SchemaKind::Float { min: 0.5, max: 4.0 } => "1", "Factor de escala global del monitor principal";
        monitor_mode: SchemaKind::Str => "preferred", "Modo de resolución/refresco del monitor (ej. preferred, highrr)";
        monitor_transform: SchemaKind::Int { min: 0, max: 7 } => "0", "Rotación/espejo Wayland del monitor (0 normal .. 7)";
        bezier_preset: SchemaKind::Str => "emphasizedDecel", "Nombre del preset de curva Bézier activa";
        bezier_p1x_pct: SchemaKind::Int { min: -100, max: 200 } => "5", "Punto de control Bézier P1.x en porcentaje";
        bezier_p1y_pct: SchemaKind::Int { min: -100, max: 200 } => "70", "Punto de control Bézier P1.y en porcentaje";
        bezier_p2x_pct: SchemaKind::Int { min: -100, max: 200 } => "10", "Punto de control Bézier P2.x en porcentaje";
        bezier_p2y_pct: SchemaKind::Int { min: -100, max: 200 } => "100", "Punto de control Bézier P2.y en porcentaje";
        cursor_theme: SchemaKind::Str => "Bibata-Modern-Ice", "Nombre del tema XCursor / Hyprcursor activo";
        active_profile: SchemaKind::Str => "Nimbo Tinta Carmesí", "Nombre descriptivo del perfil visual activo";
        custom_window_rules: SchemaKind::Str => "", "Reglas de ventana personalizadas serializadas (;;) del usuario";
        custom_env_vars: SchemaKind::Str => "GDK_BACKEND,wayland,x11;;QT_QPA_PLATFORM,wayland;xcb;;QT_QPA_PLATFORMTHEME,qt6ct;;XCURSOR_SIZE,24", "Variables de entorno adicionales serializadas (;;)";
        custom_autostart: SchemaKind::Str => "quickshell -c nimbo -d -n", "Comandos exec-once adicionales serializados (;;)";
        custom_overrides: SchemaKind::Str => "", "Directivas crudas adicionales de Hyprland";
        custom_keybinds: SchemaKind::Str => "", "Atajos de teclado personalizados serializados (;;) del usuario";
    }
    apps {
        files: SchemaKind::Str => "thunar", "Gestor de archivos predeterminado";
        terminal: SchemaKind::Str => "kitty", "Emulador de terminal predeterminado";
        browser: SchemaKind::Str => "firefox", "Navegador web predeterminado";
        code: SchemaKind::Str => "kitty -e vim", "Editor / IDE de código predeterminado";
        music: SchemaKind::Str => "vlc", "Reproductor de música predeterminado";
        chat: SchemaKind::Str => "", "Cliente de mensajería predeterminado";
    }
    network {
        smart_wifi: SchemaKind::Bool => "true", "Selección inteligente de banda y reconexión Wi-Fi";
        dns_preset: SchemaKind::Enum(&["auto", "cloudflare", "quad9", "google", "adguard", "custom"]) => "auto", "Proveedor DNS preferido de red";
        gaming_ping_mode: SchemaKind::Bool => "false", "Modo de baja latencia de paquetes para juegos";
        gaming_wmm_qos: SchemaKind::Bool => "true", "Priorización WMM QoS en tráfico interactivo";
        gaming_busy_poll: SchemaKind::Bool => "false", "Sondeo de baja latencia en pila de sockets";
        gaming_lock_bssid: SchemaKind::Bool => "true", "Fijar BSSID del AP durante sesiones sensibles a roaming";
        gaming_no_powersave: SchemaKind::Bool => "true", "Desactivar ahorro energético Wi-Fi en modo baja latencia";
    }
    audio {
        overamp_150: SchemaKind::Bool => "true", "Permitir amplificación de volumen hasta 150%";
        bt_profile: SchemaKind::Str => "a2dp-sink", "Perfil Bluetooth de audio preferido (a2dp-sink / headset-head-unit)";
        bt_latency_ms: SchemaKind::Int { min: -500, max: 2000 } => "0", "Compensación de latencia Bluetooth en milisegundos";
    }
    power {
        profile: SchemaKind::Enum(&["power-saver", "balanced", "performance"]) => "balanced", "Perfil energético del sistema (power-profiles-daemon)";
        idle_lock_timeout_sec: SchemaKind::Int { min: 0, max: 7200 } => "300", "Segundos de inactividad antes del bloqueo automático funcionando con batería (0 = desactivado)";
        idle_lock_ac_timeout_sec: SchemaKind::Int { min: 0, max: 7200 } => "600", "Segundos de inactividad antes del bloqueo automático conectada a corriente CA (0 = desactivado)";
        idle_dim_lead_sec: SchemaKind::Int { min: 0, max: 60 } => "5", "Segundos previos al bloqueo automático con oscurecimiento progresivo de pantalla (0 = desactivado)";
        idle_smart_media: SchemaKind::Bool => "true", "Pausar oscurecimiento y bloqueo solo con vídeo visible, PiP o pantalla completa (ignora solo música)";
        biometric_fprint: SchemaKind::Bool => "false", "Desbloqueo paralelo con lector de huella fprintd en LockScreen";
        biometric_howdy: SchemaKind::Bool => "false", "Desbloqueo paralelo con reconocimiento facial IR Howdy en LockScreen";
    }
    keyboard {
        layouts: SchemaKind::Str => "us,latam", "Distribuciones XKB separadas por comas";
        variants: SchemaKind::Str => "", "Variantes XKB correspondientes separadas por comas";
    }
    weather {
        city: SchemaKind::Str => "Auto", "Ciudad para pronóstico meteorológico (o Auto por IP/zona)";
        timezone: SchemaKind::Str => "UTC", "Zona horaria IANA de referencia";
    }
    notifications {
        dnd: SchemaKind::Bool => "false", "Modo No Molestar (silencia popups emergentes)";
        popups_enabled: SchemaKind::Bool => "true", "Mostrar tarjetas emergentes flotantes al recibir notificaciones";
        popup_position: SchemaKind::Enum(&["auto", "top-right", "top-left", "bottom-right", "bottom-left", "top-center"]) => "auto", "Posición en pantalla de los popups de notificación";
        popup_timeout_ms: SchemaKind::Int { min: 1500, max: 30000 } => "5000", "Duración en milisegundos de cada popup emergente";
        popup_max_visible: SchemaKind::Int { min: 1, max: 6 } => "3", "Número máximo de popups emergentes visibles simultáneamente";
        sound_enabled: SchemaKind::Bool => "true", "Reproducir efecto sonoro al recibir notificaciones";
        sound_preset: SchemaKind::Enum(&["crystal", "chime", "droplet", "pulse", "system", "custom"]) => "crystal", "Tono sonoro para notificaciones estándar";
        critical_sound_preset: SchemaKind::Enum(&["urgent", "radar", "crystal", "chime", "system", "custom"]) => "urgent", "Tono sonoro distintivo para alertas críticas";
        sound_volume_pct: SchemaKind::Int { min: 0, max: 100 } => "75", "Volumen porcentual de los sonidos de notificación";
        sound_custom_path: SchemaKind::Str => "", "Ruta opcional a archivo de audio personalizado (.wav/.ogg/.oga)";
    }
    clipboard {
        view_mode: SchemaKind::Enum(&["cards", "grid"]) => "cards", "Disposición visual del selector de portapapeles (cards o grid)";
        show_inspector: SchemaKind::Bool => "true", "Mostrar panel lateral de inspección previa en el portapapeles";
        max_items: SchemaKind::Int { min: 10, max: 500 } => "60", "Número máximo de elementos cargados desde cliphist";
    }
    widgets {
        clock: SchemaKind::Bool => "false", "Widget de escritorio: Reloj y Clima editorial";
        media: SchemaKind::Bool => "false", "Widget de escritorio: Reproductor Multimedia MPRIS";
        calendar: SchemaKind::Bool => "false", "Widget de escritorio: Calendario mensual y recordatorios";
        system: SchemaKind::Bool => "false", "Widget de escritorio: Telemetría de CPU, GPU, RAM y red";
        notes: SchemaKind::Bool => "false", "Widget de escritorio: Notas rápidas persistentes";
        locked: SchemaKind::Bool => "false", "Bloquear arrastre de widgets en el escritorio";
        scale_pct: SchemaKind::Int { min: 75, max: 135 } => "100", "Escala porcentual global de los widgets de escritorio (75..135)";
        opacity_pct: SchemaKind::Int { min: 35, max: 100 } => "86", "Opacidad porcentual del cristal de los widgets de escritorio (35..100)";
        positions: SchemaKind::Str => "", "Coordenadas personalizadas de widgets en escritorio (id:x:y separadas por coma)";
        enabled_plugins: SchemaKind::Str => "", "Lista separada por comas de IDs de plugins modulares activos";
    }
}

/// Normaliza alias de secciones (`sound` -> `audio`, `desktop` -> `bar`) para ergonomía CLI.
fn canonicalize_section_alias(section: &str) -> &str {
    match section {
        "sound" => "audio",
        "desktop" => "bar",
        other => other,
    }
}

/// Busca una entrada en el esquema canónico mediante `<section>.<key>` (con soporte de alias
/// `sound.*` -> `audio.*` y `desktop.*` -> `bar.*`, o `<key>` simple cuando no es ambiguo).
pub fn find_schema_entry(query: &str) -> Option<&'static SchemaEntry> {
    let trimmed = query.trim();
    if let Some((sec_raw, key_raw)) = trimmed.split_once('.') {
        let sec = canonicalize_section_alias(sec_raw.trim());
        let key = key_raw.trim();
        return NIMBO_SCHEMA
            .iter()
            .find(|e| e.section.eq_ignore_ascii_case(sec) && e.key.eq_ignore_ascii_case(key));
    }

    let matches: Vec<&'static SchemaEntry> = NIMBO_SCHEMA
        .iter()
        .filter(|e| e.key.eq_ignore_ascii_case(trimmed))
        .collect();
    if matches.len() == 1 {
        Some(matches[0])
    } else {
        None
    }
}

/// Valida y normaliza un valor crudo contra el tipo declarativo `SchemaKind` de `entry`.
pub fn validate_value(entry: &SchemaEntry, raw: &str) -> Result<String, String> {
    let trimmed = raw.trim();
    if trimmed.contains('\n') || trimmed.contains('\r') {
        return Err(format!(
            "Valor inválido para '{}.{}': no se permiten saltos de línea",
            entry.section, entry.key
        ));
    }
    let unquoted = trimmed
        .strip_prefix('"')
        .and_then(|s| s.strip_suffix('"'))
        .unwrap_or(trimmed);

    match entry.kind {
        SchemaKind::Bool => match unquoted.to_ascii_lowercase().as_str() {
            "true" | "1" | "on" | "yes" => Ok("true".to_string()),
            "false" | "0" | "off" | "no" => Ok("false".to_string()),
            _ => Err(format!(
                "Valor booleano inválido '{raw}' para '{}.{}' (esperado: true|false)",
                entry.section, entry.key
            )),
        },
        SchemaKind::Int { min, max } => {
            let val = unquoted.parse::<i64>().map_err(|_| {
                format!(
                    "Entero inválido '{raw}' para '{}.{}' (rango permitido: {min}..={max})",
                    entry.section, entry.key
                )
            })?;
            if val < min || val > max {
                return Err(format!(
                    "Valor {val} fuera de rango para '{}.{}' (permitido: {min}..={max})",
                    entry.section, entry.key
                ));
            }
            Ok(val.to_string())
        }
        SchemaKind::Float { min, max } => {
            let val = unquoted.parse::<f64>().map_err(|_| {
                format!(
                    "Número decimal inválido '{raw}' para '{}.{}' (rango permitido: {min}..={max})",
                    entry.section, entry.key
                )
            })?;
            if !val.is_finite() || val < min || val > max {
                return Err(format!(
                    "Valor {raw} fuera de rango para '{}.{}' (permitido: {min}..={max})",
                    entry.section, entry.key
                ));
            }
            if val.fract() == 0.0 {
                Ok(format!("{}", val as i64))
            } else {
                Ok(format!("{val}"))
            }
        }
        SchemaKind::HexColor => {
            let hex = unquoted.strip_prefix('#').unwrap_or(unquoted);
            if hex.len() != 6 || !hex.chars().all(|c| c.is_ascii_hexdigit()) {
                return Err(format!(
                    "Color hexadecimal inválido '{raw}' para '{}.{}' (formato requerido: #RRGGBB)",
                    entry.section, entry.key
                ));
            }
            Ok(format!("#{}", hex.to_ascii_uppercase()))
        }
        SchemaKind::Enum(choices) => {
            if let Some(&canonical) = choices
                .iter()
                .find(|&&c| c.eq_ignore_ascii_case(unquoted))
            {
                Ok(canonical.to_string())
            } else {
                Err(format!(
                    "Opción inválida '{raw}' para '{}.{}'. Valores permitidos: {}",
                    entry.section,
                    entry.key,
                    choices.join(", ")
                ))
            }
        }
        SchemaKind::Str => Ok(unquoted.to_string()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::BTreeMap;
    use std::fs;
    use std::path::PathBuf;

    #[test]
    fn test_validate_value_all_schema_kinds() {
        let accent = find_schema_entry("appearance.accent").unwrap();
        assert_eq!(validate_value(accent, "#f52e3e").unwrap(), "#F52E3E");
        assert_eq!(validate_value(accent, "dba453").unwrap(), "#DBA453");
        assert!(validate_value(accent, "#12345").is_err());
        assert!(validate_value(accent, "zzzzzz").is_err());

        let radius = find_schema_entry("appearance.window_radius").unwrap();
        assert_eq!(validate_value(radius, "20").unwrap(), "20");
        assert!(validate_value(radius, "-1").is_err());
        assert!(validate_value(radius, "999").is_err());

        let pos = find_schema_entry("bar.position").unwrap();
        assert_eq!(validate_value(pos, "TOP").unwrap(), "top");
        assert!(validate_value(pos, "diagonal").is_err());

        let dyn_col = find_schema_entry("appearance.dynamic_colors").unwrap();
        assert_eq!(validate_value(dyn_col, "on").unwrap(), "true");
        assert_eq!(validate_value(dyn_col, "0").unwrap(), "false");
        assert!(validate_value(dyn_col, "maybe").is_err());

        let scale = find_schema_entry("hyprland.monitor_scale").unwrap();
        assert_eq!(validate_value(scale, "1.25").unwrap(), "1.25");
        assert_eq!(validate_value(scale, "1.0").unwrap(), "1");
        assert!(validate_value(scale, "0.1").is_err());

        // Verificar alias ergonómicos sound.* y desktop.*
        assert_eq!(
            find_schema_entry("sound.overamp_150").map(|e| (e.section, e.key)),
            Some(("audio", "overamp_150"))
        );
        assert_eq!(
            find_schema_entry("desktop.desktop_count").map(|e| (e.section, e.key)),
            Some(("bar", "desktop_count"))
        );
    }

    #[test]
    fn test_zero_drift_against_defaults_conf() {
        let root = PathBuf::from(env!("CARGO_MANIFEST_DIR"));
        let defaults_path = root.join("dots/nimbo/defaults.conf");
        let raw = fs::read_to_string(&defaults_path).expect("dots/nimbo/defaults.conf must exist");

        let mut file_keys = BTreeMap::new();
        let mut section = String::new();
        for line in raw.lines() {
            let trimmed = line.trim();
            if trimmed.is_empty() || trimmed.starts_with('#') {
                continue;
            }
            if !trimmed.contains('=')
                && let Some(sec) = trimmed.strip_suffix('{')
            {
                section = sec.trim().to_string();
                continue;
            }
            if trimmed == "}" {
                section.clear();
                continue;
            }
            if let Some((k, v)) = trimmed.split_once('=') {
                let id = format!("{}.{}", section, k.trim());
                file_keys.insert(id, v.trim().to_string());
            }
        }

        // 1. Cada clave de defaults.conf debe existir en NIMBO_SCHEMA con el mismo default validado
        for (id, file_val) in &file_keys {
            let entry = find_schema_entry(id)
                .unwrap_or_else(|| panic!("Clave '{id}' de defaults.conf falta en NIMBO_SCHEMA"));
            let validated_file = validate_value(entry, file_val)
                .unwrap_or_else(|e| panic!("Default inválido en defaults.conf para '{id}': {e}"));
            let validated_schema = validate_value(entry, entry.default)
                .unwrap_or_else(|e| panic!("Default inválido en NIMBO_SCHEMA para '{id}': {e}"));
            assert_eq!(
                validated_file, validated_schema,
                "Deriva detectada entre defaults.conf y NIMBO_SCHEMA en '{id}'"
            );
        }

        // 2. Cada entrada de NIMBO_SCHEMA debe existir en defaults.conf (0 claves fantasma)
        assert_eq!(
            NIMBO_SCHEMA.len(),
            file_keys.len(),
            "Conteo de claves en NIMBO_SCHEMA ({}) difiere de defaults.conf ({})",
            NIMBO_SCHEMA.len(),
            file_keys.len()
        );
        assert_eq!(NIMBO_SCHEMA.len(), 191);

        let bar_preset = find_schema_entry("bar.preset").unwrap();
        assert_eq!(bar_preset.default, "island");
        assert_eq!(validate_value(bar_preset, "SUMI").unwrap(), "sumi");
        assert_eq!(validate_value(bar_preset, "frame").unwrap(), "frame");
        assert!(validate_value(bar_preset, "invalid").is_err());

        let bar_frame = find_schema_entry("bar.screen_frame").unwrap();
        assert_eq!(bar_frame.default, "false");
        assert_eq!(validate_value(bar_frame, "true").unwrap(), "true");

        let frame_px = find_schema_entry("bar.screen_frame_thickness").unwrap();
        assert_eq!(frame_px.default, "6");
        assert_eq!(validate_value(frame_px, "1").unwrap(), "1");
        assert_eq!(validate_value(frame_px, "24").unwrap(), "24");
        assert!(validate_value(frame_px, "0").is_err());
        assert!(validate_value(frame_px, "25").is_err());

        assert_eq!(find_schema_entry("hyprland.custom_keybinds").unwrap().default, "");
        assert_eq!(find_schema_entry("widgets.enabled_plugins").unwrap().default, "");

        for wkey in ["widgets.clock", "widgets.media", "widgets.calendar", "widgets.system", "widgets.notes", "widgets.locked"] {
            let entry = find_schema_entry(wkey).unwrap();
            assert_eq!(entry.default, "false");
            assert_eq!(validate_value(entry, "true").unwrap(), "true");
            assert_eq!(validate_value(entry, "false").unwrap(), "false");
        }
        let w_scale = find_schema_entry("widgets.scale_pct").unwrap();
        assert_eq!(w_scale.default, "100");
        assert_eq!(validate_value(w_scale, "75").unwrap(), "75");
        assert_eq!(validate_value(w_scale, "135").unwrap(), "135");
        assert!(validate_value(w_scale, "50").is_err());
        assert!(validate_value(w_scale, "200").is_err());

        let w_op = find_schema_entry("widgets.opacity_pct").unwrap();
        assert_eq!(w_op.default, "86");
        assert_eq!(validate_value(w_op, "35").unwrap(), "35");
        assert_eq!(validate_value(w_op, "100").unwrap(), "100");
        assert!(validate_value(w_op, "10").is_err());

        let w_pos = find_schema_entry("widgets.positions").unwrap();
        assert_eq!(w_pos.default, "");
        assert_eq!(validate_value(w_pos, "clock:48:48,media:48:260").unwrap(), "clock:48:48,media:48:260");

        let scheme = find_schema_entry("appearance.color_scheme").unwrap();
        assert_eq!(scheme.default, "custom");
        assert_eq!(validate_value(scheme, "custom").unwrap(), "custom");
        assert_eq!(validate_value(scheme, "CATPPUCCIN").unwrap(), "catppuccin");
        assert_eq!(validate_value(scheme, "nimbo-oro").unwrap(), "nimbo-oro");
        assert_eq!(validate_value(scheme, "solarized").unwrap(), "solarized");
        assert!(validate_value(scheme, "monokai").is_err());

        let bio_fp = find_schema_entry("power.biometric_fprint").unwrap();
        assert_eq!(bio_fp.default, "false");
        assert_eq!(validate_value(bio_fp, "true").unwrap(), "true");
        assert_eq!(validate_value(bio_fp, "off").unwrap(), "false");
        assert!(validate_value(bio_fp, "invalid").is_err());

        let bio_howdy = find_schema_entry("power.biometric_howdy").unwrap();
        assert_eq!(bio_howdy.default, "false");
        assert_eq!(validate_value(bio_howdy, "on").unwrap(), "true");
        assert_eq!(validate_value(bio_howdy, "0").unwrap(), "false");
        assert!(validate_value(bio_howdy, "nope").is_err());

        let idle_lock = find_schema_entry("power.idle_lock_timeout_sec").unwrap();
        assert_eq!(validate_value(idle_lock, "0").unwrap(), "0");
        assert_eq!(validate_value(idle_lock, "300").unwrap(), "300");
        assert_eq!(validate_value(idle_lock, "1800").unwrap(), "1800");
        assert!(validate_value(idle_lock, "-1").is_err());
        assert!(validate_value(idle_lock, "99999").is_err());

        let idle_lock_ac = find_schema_entry("power.idle_lock_ac_timeout_sec").unwrap();
        assert_eq!(idle_lock_ac.default, "600");
        assert_eq!(validate_value(idle_lock_ac, "0").unwrap(), "0");
        assert_eq!(validate_value(idle_lock_ac, "600").unwrap(), "600");
        assert_eq!(validate_value(idle_lock_ac, "1800").unwrap(), "1800");
        assert!(validate_value(idle_lock_ac, "-1").is_err());
        assert!(validate_value(idle_lock_ac, "99999").is_err());

        let idle_dim = find_schema_entry("power.idle_dim_lead_sec").unwrap();
        assert_eq!(idle_dim.default, "5");
        assert_eq!(validate_value(idle_dim, "0").unwrap(), "0");
        assert_eq!(validate_value(idle_dim, "5").unwrap(), "5");
        assert_eq!(validate_value(idle_dim, "60").unwrap(), "60");
        assert!(validate_value(idle_dim, "-1").is_err());
        assert!(validate_value(idle_dim, "61").is_err());

        let idle_smart = find_schema_entry("power.idle_smart_media").unwrap();
        assert_eq!(idle_smart.default, "true");
        assert_eq!(validate_value(idle_smart, "false").unwrap(), "false");
        assert_eq!(validate_value(idle_smart, "on").unwrap(), "true");
        assert!(validate_value(idle_smart, "maybe").is_err());

        // 3. Validar restricciones de las claves de notificaciones y sonidos
        let popup_pos = find_schema_entry("notifications.popup_position").unwrap();
        assert_eq!(validate_value(popup_pos, "top-right").unwrap(), "top-right");
        assert!(validate_value(popup_pos, "center-middle").is_err());

        let timeout = find_schema_entry("notifications.popup_timeout_ms").unwrap();
        assert_eq!(validate_value(timeout, "5000").unwrap(), "5000");
        assert!(validate_value(timeout, "1000").is_err());
        assert!(validate_value(timeout, "35000").is_err());

        let sfx = find_schema_entry("notifications.sound_preset").unwrap();
        assert_eq!(validate_value(sfx, "crystal").unwrap(), "crystal");
        assert!(validate_value(sfx, "radar").is_err());

        let crit_sfx = find_schema_entry("notifications.critical_sound_preset").unwrap();
        assert_eq!(validate_value(crit_sfx, "radar").unwrap(), "radar");
        assert_eq!(validate_value(crit_sfx, "urgent").unwrap(), "urgent");
    }
}
