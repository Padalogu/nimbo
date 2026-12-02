# DESIGN.md — Sistema de Diseño Nimbo

## 1. Identidad de Marca y Filosofía Arquitectónica

- **Producto:** **Nimbo** (Entorno de Escritorio Wayland sobre Quickshell + Hyprland 0.54+ Lua, orquestado por `nimbo`).
- **Metáfora Visual:** *Isla, Archipiélago, Uniones Líquidas G¹ y Línea de Costa* — recortes orgánicos con continuidad geométrica tangente unidos a superficies editoriales de alto contraste.
- **Elemento Arquitectónico Insignia (`NimboBar.qml`):**
  - Barra/dock unificado de **`64px` de grosor** (`barThickness = 64`, margen de desbordamiento aéreo `bubbleOverflow = 44`) con un cráter S-Curve Bézier **100% transparente** (`halfSpan = 62px`, `maxDepth = 34px`) que deja ~`14–15px` de aire libre mostrando el fondo real detrás y acuna una **burbuja activa elevada de `50×50px`** (`radius = 25px`, `elevated_bubble = true`).
  - Los módulos laterales se agrupan en **vasijas multi-lóbulo WWDC25 con continuidad tangente $G^1$** (`drawWWDC25Union2` y `drawWWDC25Union3`), unidas mediante cuellos cóncavos (`Rc` animado dinámicamente entre `6.4px` y `13.0px` al pasar el cursor o pulsar) y micro-muescas Bézier superiores que alojan perlas de acento de `5px`.

---

## 2. Contrato Dual de Color (`dynamic_colors = false` vs `dynamic_colors = true`)

Nimbo opera bajo un contrato explícito de **dos regímenes cromáticos** controlado por `appearance.dynamic_colors` y `appearance.theme` (`dark` | `light`) en la arquitectura declarativa de 3 capas (`dots/nimbo/defaults.conf` → `~/.config/nimbo/nimbo.conf` → `~/.local/state/nimbo/session.json`):

### 2.1 Modo Estático Canónico (`dynamic_colors = false`)

Cuando `dynamic_colors = false`, el shell bloquea el acento de marca en **Carmesí / Coral Nimbo (`#F52E3E`)** (o el hexadecimal personalizado en `appearance.accent`) sin depender del fondo de pantalla activo.

#### A. Identidad Oscura Canónica — *Tinta Carmesí* & Tokens Estáticos QML (`theme = dark`)

| Token / Rol | Tinta Carmesí (Base Editorial) | Superficie QML (`NimboTheme.qml`) | Uso en el Sistema |
| :--- | :--- | :--- | :--- |
| `canvas.deep` | `#0E0E11` | `#14191F` (`canvasDeep`) | Lienzo profundo de escritorio, terminal Kitty y base nocturna |
| `surface.base` / `bar` | `#151519` | `#20262A` (`surfaceBase`) / `#20272E` (`surfaceBar`) | Fondo principal de modales, paneles y barra unificada (`64px`) |
| `surface.card` | `#1C1C22` | `#2B3238` (`surfaceCard`) | Tarjetas bento, módulos de telemetría y píldoras en reposo |
| `surface.elevated` / `muted` | `#24242C` | `#343D44` (`surfaceElevated`) / `#394248` (`surfaceMuted`) | Controles interactivos, entradas de búsqueda y estados `hover` |
| `border.subtle` | `#2A2A34` | `#303940` (`borderSubtle`) | Filetes estructurales de `1px` y bordes inactivos de Hyprland |
| `accent.primary` | `#F52E3E` | `#F52E3E` (`accent`) | Burbuja activa de `50px`, perlas Bézier, toggles activos y borde enfocado |
| `accent.soft` | `#392026` | `#392026` (`accentSoft`) | Relleno suave de tarjetas/filas seleccionadas en modo oscuro |
| `text.primary` | `#F3F3F6` | `#F0F2EE` (`textPrimary`) | Titulares editoriales, iconografía activa y lectura principal |
| `text.secondary` / `muted` | `#A7AFB2` / `#737B7D` | `#A7AFB2` / `#737B7D` | Subtítulos, metadatos técnicos y etiquetas en monoespaciado |
| `pure.white` | `#FFFFFF` | `#FFFFFF` (`pureWhite`) | Contraste directo sobre superficies sólidas `#F52E3E` |

#### B. Inversión a Modo Claro — *Papel / Niebla* (`theme = light`)

| Token (`NimboTheme.qml`) | Hex | Uso |
| :--- | :--- | :--- |
| `surfaceBase` | `#F6F6F2` | Superficie principal de ventanas y paneles |
| `surfaceBar` | `#F0F2EE` | Barra/dock unificado y barras laterales de navegación |
| `surfaceCard` | `#EAECE7` | Tarjetas interactivas, rejillas bento y mosaicos de apps |
| `surfaceElevated` / `surfaceMuted` | `#E2E5DF` / `#DFE5DE` | Buscadores, píldoras secundarias y estados `hover` |
| `borderSubtle` | `#DCDFD8` | Divisor estructural nítido de `1px` |
| `accent` / `accentSoft` | `#F52E3E` / `#FCE4E4` | Acento primario carmesí y tinte suave de selección |
| `textPrimary` / `textSecondary` / `textMuted` | `#20262A` / `#737B7D` / `#A7AFB2` | Jerarquía tipográfica de tinta oscura sobre papel cálido |

### 2.2 Modo Dinámico Derivado del Fondo (`dynamic_colors = true`)

Cuando `dynamic_colors = true`:
1. **Motor unificado en Rust (`nimbo wallpaper apply/palette/restore`) + Matugen:** Al aplicar un fondo estático (`awww`/`swww`) o animado (`waywallen` headless `--no-ui --no-tray --display-backend layer-shell` con `any_window = "none"`, `0` `waywallen-hyprctl-shim` y soporte directo para Steam Workshop `431960` + `waywallen-v2.db`), `NimboTheme.qml` delega el catálogo, la aplicación unificada y el clustering perceptual a `nimbo wallpaper catalog --json`, `nimbo wallpaper apply <id> --no-reload --json` y `nimbo wallpaper palette <ruta> --json` (decodificación PPM `P6` en Rust puro sin crates externos, cacheada por `(ruta_canónica, mtime, tamaño)` en `${XDG_STATE_HOME:-~/.local/state}/nimbo/wallpaper_palettes.json`), restaurando la escena o imagen al iniciar sesión mediante `nimbo wallpaper restore`, mientras `Matugen` (`dots/matugen/config.toml`) escribe plantillas dinámicas exclusivamente en `~/.local/state/nimbo/` (`accent-override.json`, `matugen_colors.lua`, `gtk-colors.css`) sin mutar `~/.config` ni `/nix/store`.
2. **Rampas adaptativas duales (`palDark*` y `palLight*`):** Se sintetizan automáticamente rampas completas para modo oscuro y modo claro (`base`, `bar`, `card`, `elevated`, `muted`, `border`, `accentSoft`), manteniendo legibilidad WCAG al teñir sutilmente `textPrimary`/`textSecondary` con el matiz activo e invirtiendo limpiamente al alternar `theme = dark | light`.
3. **Propagación en caliente y unificación GTK/Qt/Neovim (`EROFS`-safe):**
   - Actualiza sin reiniciar procesos los bordes activos/inactivos de Hyprland (`syncHyprlandBorderColor`) y la transición GPU de onda radial (`wallpaperWaveWindow`, cuyas texturas se descargan de VRAM al concluir la animación).
   - **Neovim (`dots/nvim/init.lua`):** carga `${XDG_STATE_HOME:-~/.local/state}/nimbo/matugen_colors.lua` mediante `pcall(dofile, ...)` con observador `fs_event` sobre `~/.local/state/nimbo` y degradación limpia al tema integrado si aún no existe paleta dinámica (cero archivos generados dentro de `dots/nvim/`).
   - **GTK 3.0 / GTK 4.0 / Qt6ct (`dots/gtk-qt/`):** unifica aplicaciones externas bajo *Tinta Carmesí* (`#0E0E11` / `#151519` / `#F52E3E` / `#F3F3F6`) mediante `adw-gtk3-dark` + variables `@define-color` autónomas en `gtk-3.0/gtk.css` y `gtk-4.0/gtk.css` (que nunca fallan si `gtk-colors.css` no existe aún) y el esquema completo de 22 roles `QPalette` en `qt6ct/colors/nimbo-tinta.conf`.

---

## 3. Tipografía

- **Marca / Display:** `Manrope` (`ExtraBold`) — cabeceras de identidad y numerales destacados (`24px`–`28px`, altura de línea `100%`).
- **Interfaz Principal (`fontUI`):** `Inter` (`Regular` 400, `Medium` 500, `DemiBold` 600)
  - `Heading / Window`: `20px`–`24px`, `DemiBold`.
  - `Heading / Section`: `14px`, `DemiBold`.
  - `Body / Primary & Control`: `12px`–`13px`, `Regular`/`Medium`.
  - `Caption / Metadata`: `11px`, `Regular`.
- **Telemetría, Reloj y Atajos (`fontMono`):** `JetBrains Mono` (`Regular` 400, `Medium` 500, `Bold` 700)
  - Identificadores de escritorio (`E1..E9`), contadores de notificaciones, porcentajes de batería/CPU/GPU, reloj y teclas (`10px`–`12px`).

---

## 4. Geometría de `NimboBar`: Uniones $G^1$, Orientaciones y Auto-Ocultación

### 4.1 Dimensiones Base y Coreografía de la Burbuja Activa
- **Grosor estructural (`barThickness`):** `64px` (con `44px` de `bubbleOverflow` transparente para alojar la elevación de la burbuja sin recortar sombras ni rebotes).
- **Burbuja activa elevada (`floatingDockBubble` / `vFloatingBubble`):** esfera de **`50×50px`** (`radius = 25px`) rellena con `theme.accent` e icono interior blanco de `22px`–`24px`.
- **Cráter Bézier transparente (`barBgCanvas`):** curva cúbica simétrica (`halfSpan = 62px`, `cpShoulder = 30px`, `cpBelly = 30px`, `maxDepth = 34px`) trazada directamente sobre el `Canvas` con `clearRect`, dejando `~15px` de aire real alrededor de la esfera.
- **Animación líquida en 3 fases (`dockMorphAnim`):**
  1. **Inmersión (`90ms`, `Easing.InQuad`):** la burbuja desciende (`bubbleLift -> -0.15`, `bubbleScale -> 0.18`) mientras el cráter se invierte en un domo líquido convexo (`cradleDepth -> -0.45`).
  2. **Deslizamiento simultáneo (`280ms`, `Easing.InOutCubic`):** el eje del cráter viaja sin latencia inicial hacia la nueva ranura (`animNotchX` o `animNotchY`).
  3. **Emergencia elástica (`235ms–245ms`, `Easing.OutBack`):** desprendimiento con rebote controlado (`overshoot = 1.38–1.65`) y reapertura del cráter cóncavo (`cradleDepth -> 1.0`).

### 4.2 Uniones Tangentes $G^1$ WWDC25 (Modo Horizontal: `bottom` y `top`)
- **Izquierda:**
  - `NimboLogo` (`28×28px`: clic izquierdo abre `LauncherModal`, clic derecho abre `WallpaperModal`).
  - **Vasija $G^1$ de Notificaciones (`drawWWDC25Union2`):** círculo táctil de campana (`32px`) unido por cuello cóncavo (`Rc`) a la cápsula de conteo con muesca Bézier superior y perla de no leídos (`5px`).
  - **Vasija Triple $G^1$ de Escritorio y App (`drawWWDC25Union3`):** Lóbulo 1 circular de escritorio (`E1..E9`) ~ Lóbulo 2 de puntos/iconos de ventanas del espacio activo (`1..5` + Super Desktops `special`, `communication`, `music`) coronado por muesca S-Curve y perla de acento ~ Lóbulo 3 editorial con el título de la ventana activa.
- **Centro (`centerDock`):** `7` ranuras de `56×56px` espaciadas `14px` (`archivos`, `terminal`, `navegador`, `apps`, `codigo`, `musica`, `ajustes`), con puntos indicadores de ejecución (`4px`, `open_app_dots`) e icono monocromo dinámico para apps no ancladas en la ranura `apps`.
- **Derecha (`trayRow`):**
  - Bandeja `StatusNotifierItem` (D-Bus) + toplevels en segundo plano renderizados con filtro GPU monocromo (`MultiEffect`) que recuperan color/acento al enfocar.
  - **Cadena $G^1$ de Conectividad (`drawWWDC25Union3`, `100×32px`):** 3 lóbulos circulares tangentes (`Wi-Fi ~ Bluetooth ~ Sonido`) con micro-burbuja satélite para dispositivos Bluetooth activos.
  - **Vasija $G^1$ de Teclado (`drawWWDC25Union3`, `102×32px`):** cápsula de layout (`[ES]`) unida tangencialmente a dos indicadores circulares para `Bloq Mayús (A)` y `Bloq Num (1)`.
  - **Vasija $G^1$ de Batería (`drawWWDC25Union2`):** cápsula de porcentaje (`[100%]`) unida al círculo de estado energético (clic izquierdo abre `sub_battery`, clic derecho abre `PerformanceModal`).
  - **Vasija $G^1$ Fecha ~ Hora (`drawWWDC25Union2`):** cápsulas gemelas para calendario (`sub_calendar`) y reloj/clima (`sub_clock`) con muesca superior para recordatorios activos.

### 4.3 Cuatro Orientaciones y Modo Auto-Ocultar (`autohide`)
- **Horizontal (`bar.position = bottom | top`):** ancho completo de pantalla (`Screen.width × 108px` incluyendo `bubbleOverflow`), invirtiendo el signo del cráter Bézier y la dirección de elevación de la burbuja cuando se ancla arriba (`top`).
- **Dock Vertical (`bar.position = left | right`):** columna apilada a toda la altura (`108px × Screen.height`), con selector vertical `E1..E9`, puntos/iconos expandibles en altura, dock central de `7` ranuras (`64×52px`) con cráter Bézier lateral hacia el interior del escritorio, bandeja SNI apilada y reloj vertical en vivo.
- **Modo Auto-Ocultar (`bar.behavior = autohide`):** cambia `WlrLayershell.exclusionMode` a `ExclusionMode.Ignore` (`exclusiveZone = 0`), desliza la barra fuera del borde en `220ms` (`Easing.InOutCubic`), mantiene una franja sensora transparente de `10px` (`edgeWakeSensor`) en el borde activo con retención de `380ms` (`hideHoldTimer`), y se repliega automáticamente al abrir el carrusel inmersivo de `WallpaperModal`.

---

## 5. Arquitectura Modular de Modales, Servicios C++ Nativos y Centro de Ajustes

Todas las superficies secundarias se cargan perezosamente mediante `Loader` en `shell.qml`, en `dots/quickshell/panels/*SubPanel.qml` y en `dots/quickshell/settings/*SettingsTab.qml` usando contratos explícitos `required property`. El desmontaje de pestañas, subpaneles y modales utiliza temporizadores diferidos `unloadTimer` (`320ms` en `SystemSubModal.qml` y `SettingsModal.qml`) y el mapa `retainedOverlays` podado tras `800ms` (`modalCleanupTimer` en `shell.qml`), operando únicamente con snapshots de valores JS planos (`0` punteros C++ crudos `PwNode*`/`BluetoothDevice*` retenidos en arrays JS y `0` barridos manuales de `gc()`), manteniendo **0 superficies Wayland adicionales en reposo**.

En `NimboTheme.qml`, el descubrimiento de aplicaciones `.desktop` y resolución de iconos emplea un escáner XDG asíncrono en `sh`+`awk` (`iconResolverProc`, `~55ms`, `0` Python) combinado con `Quickshell.iconPath(..., true)` nativo en C++ —evitando explícitamente `Quickshell.DesktopEntries` debido a un *use-after-free* C++ upstream en `quickshell-git 0.3.2` (`desktopentry.cpp:540`) cuando existen entradas sobreescritas en `~/.local/share/applications/*.desktop`—. Para audio y conectividad utiliza `Quickshell.Services.Pipewire` (con `PwObjectTracker` acotado estrictamente a `[Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]` sin procesos `pactl | jq`) y `Quickshell.Services.Bluetooth`, junto con reactividad de configuración a dos velocidades (aplicación en vivo inmediata sobre Hyprland y persistencia coalescionada en disco mediante `saveConfigTimer` + esquema declarativo `define_nimbo_schema!` en `src/schema.rs`, protegida por `_loadingConfig` durante `reloadConfig`).

### 5.1 Los 9 Subpaneles Modulares de Sistema (`SystemSubModal.qml` → `dots/quickshell/panels/*SubPanel.qml`)

Anclados dinámicamente al borde activo de la barra (`388px` de ancho para `TrayMenu`, `488px` para el resto) con cabecera de micro-dock $G^1$ y burbuja superior en `SystemSubModal.qml`, delegando cada cuerpo a su componente aislado con `required property var theme` y `required property var subWindow`:

| # | Componente (`dots/quickshell/panels/`) | ID (`activeOverlay`) | Pestañas / Capacidades Principales |
| :--- | :--- | :--- | :--- |
| 1 | **`TrayMenuSubPanel.qml`** | `sub_tray_menu` | Inspector contextual D-Bus (`QsMenuOpener`) y control de procesos en segundo plano (`Enfocar`, mover a `Super+S`, `Terminar`). |
| 2 | **`NotificationsSubPanel.qml`** | `sub_notifications` | Centro de avisos con filtros `Bandeja` (`todas`), `Urgentes` (`criticas`), agrupación por `Fuentes` (`apps`), modo `Silencio` (`DND`) y vaciado rápido. |
| 3 | **`WifiSubPanel.qml`** | `sub_wifi` | Escaneo y conexión WPA/PSK (`redes`), monitor de `Tráfico` (`velocidad`), `DNS & IP`, perfil `Anti-Lag` (`gaming`) e interruptor de radio. |
| 4 | **`BluetoothSubPanel.qml`** | `sub_bluetooth` | Gestión de `Vínculos` (`dispositivos` filtrables por `todos`/`audio`/`entrada`/`otros`), perfil `Audio Hi-Fi` (A2DP/HFP) y `HCI Host` (`adaptador`). |
| 5 | **`SoundSubPanel.qml`** | `sub_sound` | Enrutamiento reactivo `Quickshell.Services.Pipewire`: `Salida` (`salida`), `Mezclador` por aplicación (`mezclador`), `Entrada` (`entrada`) y `Estudio` (balance L/R, loopback, 150%, test estéreo). |
| 6 | **`KeyboardSubPanel.qml`** | `sub_keyboard` | Conmutación de `Layouts` XKB (`layouts`), `Cadencia` de repetición (`cadencia`: Hz/ms, estado Caps/Num Lock bajo demanda) y `Touchpad`. |
| 7 | **`BatterySubPanel.qml`** | `sub_battery` | Consulta rápida energética y térmica: `Núcleos` (`nucleos`), `Térmica` (`termica`: APU W, temperaturas, estado `D3cold` de dGPU, RPMs) y `Procesos`. |
| 8 | **`CalendarSubPanel.qml`** | `sub_calendar` | `Almanaque` mensual (`almanaque`), `Agenda` cronológica (`agenda`) y creación de recordatorios locales (`nuevo`). |
| 9 | **`ClockSubPanel.qml`** | `sub_clock` | `Pronóstico` meteorológico (`pronostico`), condiciones de `Atmósfera` (`atmosfera`) y husos de reloj `Mundial` (`mundial`). |

### 5.2 Las 9 Pestañas Modulares de Ajustes (`SettingsModal.qml` → `dots/quickshell/settings/*SettingsTab.qml`)

Ventana editorial adaptativa (`hasta 1260×790px`) con buscador instantáneo global y dock superior de **9 secciones maestras** (`topDockSections`), cada una extraída como componente perezoso `Loader` (`0` RAM de árbol QML cuando está inactiva):

1. **`HyprlandSettingsTab.qml` (`hyprland` — Hyprland / HyprMod):** suite completa dividida en `Monitors`, `General & Borders` (`layout`), `Decoration & Blur` (`decor`), `Animations & Curves` (`anim` con editor interactivo de curvas Bézier), `Devices & Cursor` (`input`), `Groups, Rules & Misc` (`misc`) y `All Options` (`explorer` en vivo sobre las opciones del compositor, liberado de RAM al cerrar el modal), persistiendo overrides limpios en `~/.config/nimbo/hypr-user.lua`.
2. **`DesktopSettingsTab.qml` (`escritorio` — Escritorio / Isla y Escritorio):** orientación (`bottom`/`top`/`left`/`right`), comportamiento (`always`/`autohide`), preset de barra (`island`/`sumi`/`frame`), marco perimetral *The Frame*, burbuja elevada, estilo del selector de isla (`symbol_name`/`symbol`/`numbers`), puntos por escritorio (`1..20`), escritorios múltiples (`1..20`) y reloj 12h/24h.
3. **`AppsSettingsTab.qml` (`aplicaciones` — Apps / Apps de la Barra):** selector de aplicaciones predeterminadas para cada ranura funcional (`archivos`, `terminal`, `navegador`, `codigo`, `musica`, `chat`).
4. **`AppearanceSettingsTab.qml` (`apariencia` — Tema / Tema y Paleta):** conmutador Oscuro/Claro, activación de `dynamic_colors`, esquemas cromáticos curados (`nimbo-tinta`, `nimbo-oro`, `catppuccin`, `tokyonight`, `rose-pine`, `gruvbox`, `nord`, `dracula`, etc.), selector de acento estático, radio de esquinas (`window_radius`), brillo y Luz Nocturna (`hyprsunset`).
5. **`NetworkSettingsTab.qml` (`red` — Red / Red y Bluetooth):** gestión completa de interfaces Wi-Fi/Ethernet, perfiles DNS (Cloudflare, Google, Quad9, AdGuard) y dispositivos Bluetooth.
6. **`SoundSettingsTab.qml` (`sonido` — Sonido / Sonido y PipeWire):** selección de nodos PipeWire, ganancia de micrófono, sobreamplificación hasta `150%` y ajuste de latencia/quantum.
7. **`PowerSettingsTab.qml` (`energia` — Energía / Energía y Térmica):** perfiles `power-profiles-daemon`, Modo Cafeína, bloqueo progresivo por inactividad diferenciado CA/batería (`idleLockAcTimeoutSec`, `idleLockBatteryTimeoutSec`, `idleDimLeadSec`, `idleSmartMedia`), autenticación biométrica (`fprintd`/`Howdy`), gestión de la tarjeta **Pantalla de Arranque (SDDM)** («Marea Viva»), curvas/velocidades de ventiladores `nbfc` y presupuesto térmico.
8. **`KeyboardSettingsTab.qml` (`teclado` — Idioma / Idioma y Clima):** distribuciones XKB, velocidad/retardo de teclado, gestos de touchpad, ciudad meteorológica y acceso rápido a `nimbo.conf`.
9. **`WidgetsSettingsTab.qml` (`widgets` — Widgets / Widgets y Plugins):** activación, escala, opacidad, bloqueo de cuadrícula y reinicio de posición de los 5 widgets nativos de escritorio (`reloj`, `media`, `calendario`, `sistema`, `notas`), además de listado e interruptor de plugins QML modulares en `~/.config/nimbo/plugins/`.

### 5.3 Superficies Especializadas Adicionales
- **`NimboWaveVessel.qml` («Marea Viva»):** motor compartido de contorno líquido para tarjetas (`"card"`) y los cuatro bordes de barra (`"bar_bottom"`, `"bar_top"`, `"bar_left"`, `"bar_right"`), combinando cráter cóncavo paramétrico, resortes 1D acoplados y seguimiento pasivo de puntero/foco de teclado (`HoverHandler` + `Window.activeFocusItem`) con consumo `0%` CPU en reposo cuando `continuousBreathing = false` y `0` literales `#hex`.
- **`NimboScreenFrame.qml` («The Frame»):** marco perimetral *click-through* de los cuatro bordes de pantalla con filete interior tonal `Qt.alpha(accent, 0.35)` y 4 esquinas cóncavas dedicadas (`0` `Canvas` fullscreen y `0` literales `#hex`).
- **`NimboMonitorApp.qml` (`Nimbo · Monitor`):** monitor nativo del sistema e inspector PSI ejecutado en ventana propia (`nimbo-monitor`) sobre `nimbo monitor stream` (procesos agrupados con seguridad de cierre, CPU/GPU/RAM/PSI y optimización asistida a 1 clic).
- **`OverviewModal.qml` (`Nimbo · Exposé`):** vista panorámica en vivo (`Quickshell.Wayland.ScreencopyView` + Hyprland) sobre espacios `E1..E9` y Super Desktops.
- **`DesktopWidgetsLayer.qml` (`dots/quickshell/widgets/`):** capa inferior Wayland (`WlrLayer.Bottom`) con máscara de entrada acotada por widget sobre `DesktopWidgetFrame.qml` (`ClockWeatherWidget.qml`, `MediaDesktopWidget.qml`, `CalendarDesktopWidget.qml`, `SystemDesktopWidget.qml`, `NotesDesktopWidget.qml`).
- **`dots/sddm/nimbo/` (`Greeter SDDM «Marea Viva»`):** tema SDDM Qt6 QML puro (`Main.qml`, `NimboLogo.qml`, `NimboGreeterIcon.qml`, `NimboColors.qml`, `0` dependencias de Quickshell y `0` `#hex` en componentes visuales), sincronizado con el tema, esquema, acento y fondo de Nimbo mediante `nimbo greeter sync`.
- **`LauncherModal.qml` (`Nimbo · Apps`):** buscador de baja latencia, filtros de categoría y rejilla bento de aplicaciones `.desktop`.
- **`ControlCenterModal.qml` (`Centro de Control`):** cuadrícula `2×2` de conectividad rápida, deslizadores de volumen/brillo, reproductor MPRIS con carátula y resumen térmico.
- **`PerformanceModal.qml` (`Nimbo · Rendimiento`):** telemetría detallada de CPU, iGPU, dGPU (`D3cold` safe), NVMe, ventiladores `nbfc` y huella RSS del shell.
- **`WallpaperModal.qml`:** carrusel visual unificado para escenas y vídeos de Steam Wallpaper Engine (`waywallen` headless sobre `layer-shell` sin `waywallen-hyprctl-shim`, gestionado mediante `nimbo wallpaper apply --no-reload` y controles en vivo `nimbo wallpaper control` `pause`/`resume`/`mute`/`unmute`/`rescan`) y fondos estáticos (`awww`/`swww`) con filtrado de contenido.
- **`PickerModal.qml`:** selector sin estado de portapapeles de texto e imágenes con miniaturas cacheadas en `$XDG_RUNTIME_DIR/nimbo/clip-thumbs/<id>.png` (`nimbo picker clipboard --json`, `<5ms` en caché caliente, `0` Python) y catálogo de emojis (`nimbo picker emojis` sobre `dots/nimbo/emojis.txt`).
- **`ScreenshotModal.qml` (`Nimbo Studio`):** captura congelada por región/ventana/pantalla completa (`grim`), lienzo vectorial de anotaciones (`magick` / `swappy`), OCR multilingüe (`tesseract` `spa+eng`), lector QR (`zbarimg`) y grabación de vídeo acelerada (`gpu-screen-recorder`).
- **`KeybindsModal.qml`:** mapa interactivo ergonómico Home-Row de atajos de Hyprland y acciones IPC.
- **`LockScreenModal.qml`:** pantalla de bloqueo nativa Wayland (`ext-session-lock-v1` / `WlSessionLock`) autenticada vía PAM con `session_lock_xray = false`, controles de energía bloqueados ante intrusos y restauración automática contra caídas mediante `$XDG_RUNTIME_DIR/nimbo.lock`.

---

## 6. Radios de Esquina y Bordes

| Token | Valor | Aplicación |
| :--- | :--- | :--- |
| `radius.window` | `28px` (configurable) | Ventanas de Hyprland (`window_radius`), `LauncherModal`, `SettingsModal` y `ControlCenterModal` |
| `radius.card` | `20px` | Tarjetas bento principales, bloques de ajustes y gráficas de telemetría |
| `radius.control` | `16px` | Mosaicos rápidos de conectividad y tarjeta multimedia MPRIS |
| `radius.button` | `12px` | Entradas de búsqueda, filas interactivas y botones de acción |
| `radius.badge` | `8px` – `10px` | Insignias de atajos de teclado (`Keycaps`) y etiquetas de estado |
| `radius.pill` | `99px` (`50%`) | Vasijas $G^1$, cápsulas de escritorio, interruptores y burbuja activa (`25px` sobre `50px`) |
| `stroke.default` | `1px` interior | Filete estructural constante (`borderSubtle` en reposo, `accent` en estado activo/enfocado) |
