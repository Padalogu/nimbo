# Nimbo

[![Verify Nimbo](https://github.com/Padalogu/nimbo/actions/workflows/verify.yml/badge.svg)](https://github.com/Padalogu/nimbo/actions/workflows/verify.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-F52E3E.svg)](./LICENSE)
![Rust 2024 · 0 Crates](https://img.shields.io/badge/Rust_2024-0_crates_externos-181C20.svg)
![Distros](https://img.shields.io/badge/Distros-Arch_%7C_CachyOS_%7C_Fedora_%7C_NixOS-262D32.svg)

Motor de aprovisionamiento multi-distribución, enlazado simbólico transaccional, motor cromático perceptual y auditoría térmica en Rust **libre de dependencias externas** (`nimbo`), junto con el entorno de escritorio Wayland **Nimbo** (Quickshell Qt6/QML modular de cero polling + Hyprland 0.54+ configurado en Lua).

Consulte las especificaciones visuales, geométricas ($G^1$ WWDC25), modulares y cromáticas en [**DESIGN.md**](./DESIGN.md).

## Inicio Rápido

```bash
# Arch / CachyOS / Fedora — compila nimbo y abre el instalador interactivo TUI
git clone https://github.com/Padalogu/nimbo.git
cd nimbo
./bootstrap.sh

# Previsualización segura sin modificar archivos ni instalar paquetes
./bootstrap.sh --dry-run
```

En **NixOS / Home Manager**, importa el Flake directamente con `git+https://github.com/Padalogu/nimbo?dir=nix`. Detalles completos y opciones por distribución en la [Sección 4](#4-instalación-y-portabilidad-multi-distro).

---

## 1. Arquitectura General

El sistema se divide en dos componentes acoplados por archivos declarativos, CLI JSON RFC 8259 e IPC sin demonios intermedios redundantes:

1. **`nimbo` (CLI unificado en Rust 2024, `0` crates externos):**
   - Compila exclusivamente contra la biblioteca estándar de Rust (`[dependencies]` vacío en `Cargo.toml`), permitiendo compilación 100% *offline* tanto en `bootstrap.sh` como en NixOS (`buildRustPackage`) mediante el binario nativo `~/.local/bin/nimbo`.
   - Resuelve y audita paquetes multi-distribución (`Arch/CachyOS`, `Fedora`, `NixOS`) desde `manifests/packages.toml` (`nimbo pkgs`, `nimbo pkgs check`) y cachea capacidades de binarios en arranque (`$XDG_RUNTIME_DIR/nimbo/caps.json`, invalidada por huella FNV-1a de `$PATH` + `mtime` en `nimbo caps`).
   - Ejecuta enlazado y desenlazado simbólico transaccional (`nimbo link`, `nimbo unlink`) con validación pre-vuelo (`fs::canonicalize`), respaldos automáticos y *rollback* completo ante fallos.
   - Gestiona configuración en **3 capas** (`dots/nimbo/defaults.conf` → `~/.config/nimbo/nimbo.conf` → `~/.local/state/nimbo/session.json`) respaldada por un esquema declarativo cero-deriva (`define_nimbo_schema!` en `src/schema.rs`, `191` claves canónicas en `12` secciones vía `nimbo config list|get|set|reset`), trazabilidad de procedencia (`--explain`) y protección contra `EROFS` en `/nix/store`.
   - Unifica el catálogo, aplicación, restauración en login y control en vivo de **Steam Wallpaper Engine (`waywallen`)** y fondos estáticos (`awww`/`swww`) sin `waywallen-hyprctl-shim` (`nimbo wallpaper catalog|apply|restore|status|control|palette`), selector sin estado de portapapeles con miniaturas paralelas y emojis (`nimbo picker clipboard|emojis`), sintetizador procedural WAV (`nimbo sound-fx`), biometría (`nimbo biometric`), analizador FFT PipeWire (`nimbo spectrum`), plugins QML (`nimbo plugins`), telemetría/control PSI (`nimbo monitor`), greeter SDDM Qt6 «Marea Viva» (`nimbo greeter`) y generador de autocompletado (`nimbo completions`).
   - Audita telemetría energética y térmica leyendo directamente `/sys/class/hwmon`, `/sys/class/powercap`, `/sys/class/drm` y `/proc`, resolviendo topología multi-GPU determinista por ruta PCI inmutable (`/dev/dri/by-path/pci-...-card` vía `nimbo gpu status|drm-env`) y respetando estrictamente `D3cold`.

2. **`Nimbo` (Wayland Desktop Shell, Compositor & SDDM Greeter):**
   - **Quickshell Modular (`dots/quickshell/` — `64` archivos QML, incluidos `13` servicios `QtObject` en `dots/quickshell/services/`):** interfaz reactiva Qt6/QML con descubrimiento XDG asíncrono de `.desktop` e iconos en `sh`+`awk` (`iconResolverProc`, `~55ms`, `0` Python) + `Quickshell.iconPath(..., true)` nativo en C++ (evitando `Quickshell.DesktopEntries` por *use-after-free* upstream en `quickshell-git 0.3.2` `desktopentry.cpp:540`), audio y Bluetooth reactivos vía `Quickshell.Services.Pipewire` y `Quickshell.Services.Bluetooth`, y desmontaje diferido (`unloadTimer` `320ms` y `retainedOverlays` `800ms`, `0` barridos `gc()`). Incluye barra/marco $G^1$ con contorno «Marea Viva» (`NimboBar.qml`, `NimboWaveVessel.qml`, `NimboScreenFrame.qml`), `9` subpaneles perezosos (`dots/quickshell/panels/*SubPanel.qml`), `9` pestañas maestras de ajustes (`dots/quickshell/settings/*SettingsTab.qml`), capa de `5` widgets de escritorio (`dots/quickshell/widgets/` + `DesktopWidgetsLayer.qml`), monitor independiente (`NimboMonitorApp.qml`), Exposé en vivo (`OverviewModal.qml`), estudio de capturas/grabación con OCR/QR y HUD privado (`ScreenshotModal.qml`, `RecordingControlOverlay.qml`) y bloqueo nativo `ext-session-lock-v1` (`LockScreenModal.qml`).
   - **SDDM Greeter «Marea Viva» (`dots/sddm/nimbo/` — `4` archivos Qt6 QML puros):** pantalla de arranque Qt6 sin dependencias de Quickshell ni literales `#hex` en `Main.qml`/`NimboLogo.qml`/`NimboGreeterIcon.qml`, sincronizada automáticamente con el esquema, fondo y modo de color de Nimbo vía `nimbo greeter sync`.
   - **Hyprland 0.54+ Lua (`dots/hypr/`) y Unificación GTK/Qt/Neovim (`dots/gtk-qt/`, `dots/nvim/`):** configuración modular en Lua (`hyprland.lua`) con restauración automática del fondo en login (`nimbo wallpaper restore` en `execs.lua`), temas declarativos *Tinta Carmesí* para GTK 3.0, GTK 4.0 y Qt6ct, y recarga cromática dinámica en Neovim desde `$XDG_STATE_HOME/nimbo/matugen_colors.lua`.

---

## 2. Estructura del Repositorio

```text
nimbo/
├── Cargo.toml                 # Manifiesto Rust 2024 (0 dependencias externas)
├── Cargo.lock                 # Lockfile sin crates externos (compilación Nix offline)
├── bootstrap.sh               # Inicializador seguro: semilla Rust -> build -> pkgs -> link -> doctor
├── DESIGN.md                  # Especificación del sistema de diseño Nimbo (G¹, tokens, paneles)
├── README.md                  # Documentación técnica, CLI, NixOS Flake e IPC
├── manifests/
│   └── packages.toml          # Presupuestos térmicos, paquetes (arch/fedora/nix) y [[links]]
├── nix/
│   ├── flake.nix              # Flake NixOS (binario nimbo offline, overlay y módulo HM)
│   └── hm-module.nix          # Módulo Home Manager dinámico sobre manifests/packages.toml (EROFS-safe)
├── scripts/
│   ├── smoke-clean-home.sh    # Smoke-test E2E en $HOME aislado y auditoría anti-rastros personales
│   └── verify.sh              # Gate QA: cargo test, Qt6 qmllint (68 QML), guardias ES2019/#hex y completions
├── src/
│   ├── main.rs                # Enrutador CLI (nimbo, --json global, doctor --fix y subcomandos)
│   ├── biometric.rs           # Ciclo 1:1 de paquetes, hardware y registro biométrico (fprintd/Howdy)
│   ├── caps.rs                # Caché en RAM ($XDG_RUNTIME_DIR/nimbo/caps.json) invalidada por $PATH + mtime
│   ├── codec.rs               # Escapado JSON RFC 8259 y parser TOML consciente de comillas
│   ├── completions.rs         # Generador cero-deriva de autocompletado nativo (zsh/bash/fish)
│   ├── greeter.rs             # Gestión y sincronización del tema SDDM Qt6 «Marea Viva»
│   ├── linker.rs              # Enlazador y desenlazador simbólico transaccional con rollback
│   ├── manifest.rs            # Lector sin crates de manifests/packages.toml
│   ├── monitor.rs             # Telemetría nativa PSI, optimización a 1 clic y control seguro de procesos
│   ├── notify_sfx.rs          # Sintetizador procedural WAV 48kHz estéreo (6 presets) y reproductor PipeWire/Pulse/ALSA
│   ├── picker.rs              # Portapapeles paralelo (clip-thumbs en RAM) y buscador de emojis sin estado
│   ├── plugins.rs             # Gestor y generador de plugins QML modulares en ~/.config/nimbo/plugins
│   ├── schema.rs              # Macro declarativa define_nimbo_schema! (191 claves canónicas en 12 secciones)
│   ├── spectrum.rs            # Analizador FFT PipeWire en tiempo real (NDJSON)
│   ├── system.rs              # Detección de distro, kernel, memoria y estado de paquetes instalados
│   ├── thermal.rs             # Telemetría /sys & /proc y resolutor PCI /dev/dri/by-path preservando D3cold
│   ├── theme.rs               # Resolución de 3 capas (--explain) y escritura atómica in-place EROFS/symlink-safe
│   └── wallpaper.rs           # Catálogo unificado, extractor PPM P6, esquemas curados y D-Bus waywallen Daemon1
└── dots/
    ├── quickshell/            # Shell QML (shell.qml, NimboBar, NimboWaveVessel, NimboScreenFrame, NimboMonitorApp y modales)
    │   ├── services/          # 13 servicios QtObject puros bajo fachada NimboTheme.qml
    │   ├── panels/            # 9 subpaneles modulares (*SubPanel.qml con required property)
    │   ├── settings/          # 9 pestañas modulares de ajustes (*SettingsTab.qml con carga perezosa)
    │   └── widgets/           # 5 widgets nativos de escritorio sobre DesktopWidgetFrame.qml
    ├── sddm/
    │   └── nimbo/             # Greeter SDDM Qt6 puro «Marea Viva» (Main.qml, NimboLogo, NimboGreeterIcon, NimboColors)
    ├── hypr/                  # Configuración Lua de Hyprland 0.54+ (hyprland.lua, hyprland/*.lua)
    ├── nimbo/                 # defaults.conf (base solo lectura), nimbo.conf, emojis.txt y scripts/nimbo-monitor
    ├── gtk-qt/                # Temas Tinta Carmesí para gtk-3.0/, gtk-4.0/ y qt6ct/ (22 roles QPalette)
    ├── wallpapers/            # Fondos base del sistema (tinta.svg + compañero rasterizado tinta.png)
    ├── matugen/               # Plantillas EROFS-safe que escriben solo en ~/.local/state/nimbo/
    ├── kitty/                 # Configuración de terminal Kitty sincronizada con la paleta Nimbo
    ├── nvim/                  # Configuración Neovim con pcall(dofile, ...) sobre XDG_STATE_HOME/nimbo
    ├── starship/              # Prompt minimalista starship.toml
    ├── yazi/                  # Gestor de archivos de terminal Yazi
    └── zsh/                   # Configuración de shell Zsh con autocompletado nimbo en caché
```

---

## 3. Arquitectura de Configuración en 3 Capas y Estado `EROFS`-Safe

Nimbo separa estrictamente la línea base inmutable, las preferencias declarativas del usuario y el estado efímero en tiempo de ejecución para funcionar tanto en repositorios Git locales como en sistemas inmutables (`/nix/store`):

| Capa | Ruta | Propósito y Garantías |
| :--- | :--- | :--- |
| **1. Base Canónica (Solo Lectura)** | `dots/nimbo/defaults.conf` (enlazado en `~/.config/nimbo/defaults.conf`) | Valores por defecto documentados y libres de PII bajo la identidad *Tinta Carmesí* (`#F52E3E`). Actúa como respaldo determinista cuando una clave no está sobreescrita por el usuario. |
| **2. Preferencias de Usuario** | `~/.config/nimbo/nimbo.conf` + `~/.config/nimbo/hypr-user.lua` | Configuración declarativa local del usuario. Se inicializa como archivo regular escribible (`0644`) sin enlazar directamente contra `dots/nimbo/nimbo.conf` (evita ensuciar el repositorio Git en `nimbo update` y errores `EROFS` en `/nix/store`), preservando cualquier symlink editable preexistente mediante `fs::canonicalize` + `.tmp` + `rename` atómico. En `hypr-user.lua`, el bloque `-- <<< NIMBO:USER:START >>> ... -- <<< NIMBO:USER:END >>>` se preserva íntegro en `nimbo refresh-config` y en guardados de Quickshell. |
| **3. Estado Efímero, Backups y Cachés** | `${XDG_STATE_HOME:-~/.local/state}/nimbo/` | Contiene `session.json` (`scanned_networks`, `recent_emojis`, `pinned`), `backups/` (hasta `20` instantáneas previas de `nimbo.conf` y `hypr-user.lua` para proteger `/home` incluso cuando `snapper` cubre solo `/`), `wallpaper_palettes.json`, `matugen_colors.lua` (Neovim), `gtk-colors.css`, `accent-override.json` y `scheme/current.lua`. Ninguna plantilla de `matugen` ni proceso del shell escribe archivos generados dentro de `~/.config` ni de `dots/nvim/`. |
| **Centinela de Seguridad y Cachés en RAM** | `${XDG_RUNTIME_DIR}/nimbo.lock`, `${XDG_RUNTIME_DIR}/nimbo/caps.json`, `${XDG_RUNTIME_DIR}/nimbo/clip-thumbs/` y `${XDG_RUNTIME_DIR}/nimbo-dgpu-vram.cache` | Archivos efímeros en `tmpfs` de usuario. `nimbo.lock` (`0600`) persiste el estado de bloqueo ante reinicios accidentales de `quickshell` hasta autenticación PAM exitosa; `caps.json` evita búsquedas repetidas en `$PATH`; `clip-thumbs/<id>.png` cachea miniaturas de imágenes de `cliphist` (`<5ms` en caliente). |

### 3.1 Steam Wallpaper Engine (`waywallen`) sin `waywallen-hyprctl-shim` y Subsistemas TRIZ

Nimbo soporta escenas interactivas y vídeos de **Steam Wallpaper Engine** (Workshop AppID `431960`) como ciudadanos de primera clase eliminando por completo `waywallen-hyprctl-shim` y cualquier polling de procesos:

1. **Ejecución Headless sobre `wlr-layer-shell` (`any_window = "none"`):** `waywallen` se lanza exclusivamente en modo sin interfaz ni bandeja (`--no-ui --no-tray --display-backend layer-shell`) con `any_window = "none"`, `fullscreen = "pause"`, `session_locked = "stop"` y `hide_tray_icon = true` en `~/.config/waywallen/config.toml`, impidiendo que el demonio invoque internamente subprocesos `hyprctl`.
2. **Restauración Automática en Inicio de Sesión (`dots/hypr/hyprland/execs.lua`):** al arrancar Hyprland, `nimbo wallpaper restore` inspecciona la clave `wallpaper` efectiva en las 3 capas (`nimbo.conf` / `defaults.conf`). Si apunta a una escena `we:<ID>`, inicia `waywallen` headless y aplica la escena vía D-Bus (`ApplyById` / `ApplyViaPortal`); si es estática (`static:...` o ruta), la aplica mediante `awww`/`swww` (con degradación limpia a `awww-daemon`/`swww-daemon` si `nimbo` aún no ha sido compilado).
3. **Resolución Unificada de Steam Workshop y `waywallen-v2.db`:** `nimbo wallpaper catalog|apply|restore|status|control` fusiona la base SQLite `~/.local/share/waywallen/waywallen-v2.db` con `steamapps/workshop/content/431960`. Al invocar `nimbo wallpaper apply <we:ID|workshop_id> [--no-reload] [--json]`, `nimbo` traduce `external_id` al `item.id` interno de SQLite, dispara automáticamente `Rescan` por D-Bus + reconsulta si el usuario acaba de suscribirse a un ítem nuevo en Steam Workshop, extrae la paleta perceptual PPM `P6` + plantillas `matugen`, y actualiza `nimbo.conf`. Con `--no-reload`, `NimboTheme.qml` utiliza `nimbo wallpaper apply` como único backend tanto para `waywallen` como para fondos estáticos sin provocar bucles de `reloadConfig`.
4. **Control Reactivo D-Bus desde el Socket de Hyprland (`0` forks de `hyprctl`):** `NimboTheme.qml` escucha directamente el socket de eventos de Hyprland y gobierna `org.waywallen.waywallen.Daemon1` (`Pause`, `Resume`, `Mute`, `Unmute`) según ocupación de ventanas o pantalla completa, mientras `WallpaperModal.qml` expone filtros (`Todos`, `Escenas` / `Wallpaper Engine`, `Videos`, `Estáticos`) y controles en vivo respaldados por `nimbo wallpaper control <pause|resume|mute|unmute|rescan|fps>`.
5. **Resoluciones Arquitectónicas TRIZ Complementarias:**
   - **Esquema Declarativo Cero-Deriva (`src/schema.rs`):** `define_nimbo_schema!` valida en compilación y ejecución las `191` claves canónicas en `12` secciones (`nimbo config list|get|set|reset`), mientras la UI aplica cambios de geometría/decoración a dos velocidades (efecto inmediato vía IPC de Hyprland y escritura atómica coalescionada en `saveConfigTimer`).
   - **GPU Multi-Ruta Determinista (`nimbo gpu status|drm-env`):** resuelve nodos `/dev/dri/by-path/pci-...-card` por fabricante PCI (`0x1002` AMD / `0x8086` Intel iGPU primero, `0x10de` NVIDIA dGPU segundo) leyendo solo `sysfs` sin despertar `D3cold`, evitando inversiones `card0`/`card1` entre arranques del kernel.
   - **Picker Sin Estado y Caché de Capacidades (`src/picker.rs`, `src/caps.rs`):** `nimbo picker clipboard` decodifica miniaturas nuevas en paralelo (`std::thread::scope`) hacia `$XDG_RUNTIME_DIR/nimbo/clip-thumbs/<id>.png` (`0` forks de `cliphist decode` en aperturas subsecuentes) y `nimbo caps` sirve rutas de binarios verificadas en `~1ms`.

---

## 4. Instalación y Portabilidad Multi-Distro

### 4.1 Arch / CachyOS y Fedora (`bootstrap.sh`)

```bash
git clone https://github.com/Padalogu/nimbo.git
cd nimbo

# En terminal TTY interactiva: compila nimbo y lanza el instalador TUI guiado (`nimbo install`)
./bootstrap.sh

# Flujo clásico sin TUI (confirmaciones en consola o totalmente automático con -y)
./bootstrap.sh --no-tui
./bootstrap.sh -y

# Previsualización completa sin modificar paquetes, sistema ni disco
./bootstrap.sh --dry-run
nimbo install --dry-run --non-interactive --json

# Compilar nimbo y enlazar dotfiles omitiendo paquetes del sistema
./bootstrap.sh --skip-pkgs

# Ejecutar puerta de verificación QA completa (--live añade auditoría del shell activo) y smoke-test aislado
./scripts/verify.sh
./scripts/verify.sh --live
./scripts/smoke-clean-home.sh
```

Al instalar, `bootstrap.sh` (y el Flake `nix/flake.nix`) expone el binario **`nimbo`** (`~/.local/bin/nimbo`). En Zsh (`dots/zsh/.zshrc`), el script de autocompletado se cachea en `${XDG_CACHE_HOME:-~/.cache}/nimbo/completions.zsh` y solo se regenera cuando cambia la fecha del binario (`0` *forks* en arranques posteriores). Para otros intérpretes:

```bash
# Bash
eval "$(nimbo completions bash)"

# Fish
nimbo completions fish | source
```

Los enlaces de `dots/gtk-qt/` declarados en `manifests/packages.toml` apuntan a archivos individuales (`gtk-3.0/settings.ini`, `gtk-3.0/gtk.css`, `gtk-4.0/settings.ini`, `gtk-4.0/gtk.css`, `qt6ct/qt6ct.conf`, `qt6ct/colors/nimbo-tinta.conf`), preservando intactos archivos de estado de usuario como `~/.config/gtk-3.0/bookmarks` o `~/.config/gtk-4.0/servers`.

### 4.2 NixOS y Home Manager (`nix/flake.nix` + `nix/hm-module.nix`)

El directorio `nix/` expone un Flake reproducible (`packages.<system>.nimbo`, `overlays.default`, `homeManagerModules.default`) que compila `nimbo` *offline* (`cargoLock.lockFile = ../Cargo.lock` con `0` crates externos) y lee directamente `manifests/packages.toml` mediante `builtins.fromTOML`, resolviendo rutas con punto (`kdePackages.qt6ct`, `qt6.qtbase`, `nerd-fonts.jetbrains-mono`) vía `lib.attrByPath` y agrupando `python3Packages.*` en `pkgs.python3.withPackages`:

```nix
# flake.nix del sistema o configuración Home Manager
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    nimbo.url = "git+https://github.com/Padalogu/nimbo?dir=nix";
  };

  outputs = { nixpkgs, home-manager, nimbo, ... }: {
    homeConfigurations."usuario" = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        nimbo.homeManagerModules.default
        {
          programs.nimbo = {
            enable = true;
            enableGtkQtTheming = true;
            modules = [ "core" "shell_ui" "theming" "cli_suite" ];
          };
        }
      ];
    };
  };
}
```

Durante `home.activation`, `hm-module.nix` enlaza los árboles inmutables (`hypr`, `quickshell/nimbo`, `kitty`, `nvim`, `matugen`, `nimbo/defaults.conf`, `gtk-qt`) hacia `/nix/store`, mientras inicializa `~/.config/nimbo/nimbo.conf` con `install -m 0644` como archivo regular escribible para que los cambios desde la interfaz gráfica nunca encuentren `EROFS`.

---

## 5. Referencia Completa del CLI `nimbo`

La bandera global `--json` puede colocarse en **cualquier posición** de los argumentos y produce salida JSON estrictamente válida según **RFC 8259**.

| Comando | Descripción |
| :--- | :--- |
| `nimbo doctor [--fix] [--json]` *(alias: `status`)* | Audita distribución, kernel, RAM, potencia APU/CPU (`W`), CPU%, iGPU, `D3cold` de dGPU, ventiladores, RSS del shell y Btrfs/`snapper`. Con `--fix` crea directorios faltantes, inicializa `nimbo.conf`, limpia temporales `*.tmp.*` (>60s) y elimina rastros obsoletos de `waywallen-hyprctl-shim`. |
| `nimbo pkgs [modulo] [--raw] [--json]` | Muestra o exporta el plan de paquetes (`core`, `shell_ui`, `theming`, `cli_suite`; excluye `optional_cli` salvo petición explícita) para `arch`, `fedora` o `nixos`. |
| `nimbo pkgs check [modulo] [--json]` | Verifica qué paquetes declarados en `manifests/packages.toml` están instalados en el sistema (`pacman -Qq`, `rpm -q` o fallback de binarios). |
| `nimbo link [modulo...] [--dry-run] [--json]` | Verifica en pre-vuelo todos los orígenes de `[[links]]`, respalda colisiones previas como `<destino>.nimbo-bak-<epoch>` y crea symlinks canónicos con *rollback* transaccional. |
| `nimbo unlink [modulo...] [--dry-run] [--json]` | Elimina de forma segura symlinks de `[[links]]` que apunten dentro de `repo_root` y restaura backups previos sin tocar archivos del usuario. |
| `nimbo config list [--explain] [--json]` | Lista el esquema canónico completo (`191` claves en `12` secciones definidas en `src/schema.rs`) con restricciones de tipo y procedencia por capas (`defaults.conf`, `nimbo.conf`, `session.json`). |
| `nimbo config get <section.key> [--explain] [--json]` | Consulta valor efectivo, tipo, restricciones, valor por defecto y capa activa de cualquier clave (incluyendo alias heredados). |
| `nimbo config set <section.key> <valor> [--no-reload] [--no-hooks] [--json]` | Valida contra `define_nimbo_schema!` y actualiza atómicamente *in-place* `nimbo.conf` (preservando symlinks, comentarios y sistemas `EROFS`). |
| `nimbo config reset <section.key> [--no-reload] [--no-hooks] [--json]` | Restaura una clave a su valor canónico de `defaults.conf` de forma atómica. |
| `nimbo config sync-apps [--slot <browser\|files\|terminal\|code>] [--json]` | Resuelve `.desktop` por slot y sincroniza `apps.*` con `xdg-mime`/`gio`, `hypr-vars.lua` y `environment.d` (sin interferencia de `$BROWSER`). |
| `nimbo refresh-config [--dry-run] [--no-backup] [--no-reload] [--sync-apps] [--json]` *(alias: `config refresh`)* | Sincroniza claves nuevas de `defaults.conf` / `NIMBO_SCHEMA` dentro de `nimbo.conf` sin pisar personalizaciones ni claves extra y garantiza el bloque preservado `-- <<< NIMBO:USER:START >>>` en `hypr-user.lua`. |
| `nimbo update [--dry-run\|--check] [--no-pull] [--no-build] [--no-link] [--no-refresh] [--no-snapshot] [--no-reload] [--no-hooks] [--allow-dirty] [--json]` | Ciclo de actualización seguro por pasos: verificación previa, backup XDG local, snapshot Btrfs `pre`/`post` (`snapper` sin `sudo`), `git pull --ff-only`, compilación release e instalación atómica en `~/.local/bin/nimbo`, `link`, `refresh-config`, `caps`/`sync-apps`, recarga IPC y hooks `post-update`. |
| `nimbo snapshot <status\|list\|create\|diff\|rollback\|backups> [opciones] [--json]` *(alias: `snap`)* | Inspecciona la topología Btrfs (`flat-subvol` / `snapper-default-subvol`), gestiona instantáneas `snapper` (`--jsonout`, rollback seguro con `--confirm` y snapshot previo), y administra respaldos locales en `~/.local/state/nimbo/backups/`. |
| `nimbo hooks <status\|list\|init\|run\|test> [evento] [opciones] [--json]` | Audita permisos/seguridad, genera plantillas `0755` y ejecuta hooks de usuario en `~/.config/nimbo/hooks/` (`theme-set`, `wallpaper-set`, `post-update`) con anti-recursión y timeout acotado. |
| `nimbo theme [status] [--explain] [--json]` *(alias CLI: `nimbo`)* | Inspecciona la configuración visual efectiva y su origen por capas (`nimbo.conf`, `defaults.conf`, `built-in` y `session.json`). |
| `nimbo theme scheme <list\|nombre\|dynamic\|custom> [--no-reload] [--no-hooks] [--json]` | Lista los esquemas curados (`nimbo-tinta`, `nimbo-oro`, `catppuccin`, `tokyonight`, `rose-pine`, `gruvbox`, `nord`, `dracula`, `everforest`, `kanagawa`, `solarized`), activa modo dinámico o mantiene acento manual sincronizando apps satélite, SDDM y hooks `theme-set`. |
| `nimbo theme <light\|dark\|toggle\|accent #hex\|position pos\|bubble on\|off\|sync-apps> [--no-reload] [--no-hooks] [--json]` | Actualiza `nimbo.conf`, sincroniza aplicaciones satélite (Kitty, Neovim, GTK, Qt6ct, SDDM Greeter), dispara hooks `theme-set` y recarga Quickshell. |
| `nimbo wallpaper <catalog\|list\|status\|apply\|restore\|control\|palette\|stop\|enforce-thermal> [--no-reload] [--no-hooks] [--json]` | Gestión unificada de **Steam Wallpaper Engine (`waywallen` D-Bus Daemon1)** y fondos estáticos (`awww`/`swww`), extracción de paleta PPM `P6` en Rust, política energética `any_window = "none"` y disparo de hooks `wallpaper-set`. |
| `nimbo gpu <status\|drm-env> [--json]` | Inspecciona `/sys/class/drm/card*` y `/dev/dri/by-path/*-card` sin despertar `D3cold`, emitiendo `AQ_DRM_DEVICES` determinista iGPU → dGPU. |
| `nimbo picker <clipboard\|emojis> [query] [--limit N] [--json]` | Consulta sin estado del historial `cliphist` con miniaturas cacheadas en `$XDG_RUNTIME_DIR/nimbo/clip-thumbs/` y buscador multilingüe de emojis. |
| `nimbo sound-fx <play\|list\|ensure> [preset] [--volume 0..100] [--custom ruta] [--critical] [--sync] [--json]` | Sintetiza de forma procedural en `$XDG_RUNTIME_DIR/nimbo/sounds/` 6 efectos WAV 48kHz (`crystal`, `chime`, `droplet`, `pulse`, `urgent`, `radar`) y reproduce avisos vía `pw-play`/`paplay`/`aplay`. |
| `nimbo biometric <status\|enable\|disable\|enroll> [fprint\|howdy] [--dry-run] [--keep-pkg] [--no-reload] [--json]` | Gestiona el ciclo completo de huella digital (`fprintd`) e infrarrojos faciales (`howdy`), detección de hardware y registro de usuario. |
| `nimbo caps [--refresh] [--json]` | Consulta o regenera la caché de capacidades y rutas de binarios en `$XDG_RUNTIME_DIR/nimbo/caps.json` (invalidada por huella FNV-1a de `$PATH` + `mtime`). |
| `nimbo spectrum [--bins N] [--fps N] [--frames N] [--raw]` | Analizador FFT PipeWire en tiempo real (salida NDJSON limpia sin procesos huérfanos). |
| `nimbo plugins <list\|catalog\|install\|init\|enable\|disable\|validate> [args] [--json]` | Catálogo nativo (`pomodoro`, `world-clock`, `countdown`, `habits`), instalación validada, activación y auditoría de contrato visual en `~/.config/nimbo/plugins/`. |
| `nimbo monitor <snapshot\|stream\|signal\|optimize> [opciones] [--json]` *(alias CLI: `sysmon`)* | Telemetría nativa `/proc` + PSI, modo eco/perfiles de energía a 1 clic y envío seguro de señales (`TERM`, `KILL`, `INT`, `STOP`, `CONT`). |
| `nimbo greeter <status\|sync\|preview\|install\|uninstall> [--dry-run] [--json]` *(alias CLI: `sddm`)* | Sincroniza paleta/fondo activo hacia el Greeter SDDM Qt6 «Marea Viva», permite previsualizarlo y gestiona su instalación en `/usr/share/sddm/themes/nimbo` + `/etc/sddm.conf.d/99-nimbo.conf`. |
| `nimbo completions <zsh\|bash\|fish> [--json]` | Emite el script de autocompletado nativo con subcomandos, flags, eventos de hooks, catálogo de plugins, las `191` claves de `NIMBO_SCHEMA` y los esquemas curados de `theme scheme`. |
| `nimbo install [--non-interactive] [--dry-run] [--modules ...] [--theme dark\|light] [--scheme <id>] [--plugins ...] [--hooks ...] [--detect-apps\|--no-detect-apps] [--with-greeter] [--json]` *(alias: `installer`, `setup`)* | Asistente interactivo TUI guiado en terminal (6 pasos, `0` crates externos sobre ANSI/`stty`) y ejecutor transaccional de 11 pasos (`backup_local`, `snapshot_pre`, `packages`, `link`, `refresh_config` con autodetección opcional de apps comunes por distro, `appearance`, `plugins`, `hooks`, `post_sync`, `greeter` opt-in, `snapshot_post`). |

### 5.1 Hooks de Usuario (`~/.config/nimbo/hooks/`) y Contrato Visual de Plugins

- **Hooks de usuario (`src/hooks.rs`):** soporta scripts directos (`~/.config/nimbo/hooks/<evento>`) y directorios drop-in ordenados (`<evento>.d/*`) para `theme-set`, `wallpaper-set` y `post-update`. Valida permisos (`0755`, rechazo de archivos `o+w`, `setuid`/`setgid` o propietario distinto), evita recursión (`NIMBO_HOOK_ACTIVE=1`), ejecuta sin `sh -c`, aplica *timeout* acotado (5s por defecto, 64 KiB por stream) e inyecta contexto estructurado (`NIMBO_HOOK_EVENT`, `NIMBO_THEME`, `NIMBO_COLOR_SCHEME`, `NIMBO_ACCENT`, `NIMBO_WALLPAPER`, etc.). Un fallo en un hook nunca bloquea ni aborta `theme`, `wallpaper` ni `update`, y puede omitirse con `--no-hooks`.
- **Plugins nativos con contrato visual estricto (`src/plugins.rs`):** todo plugin bajo `~/.config/nimbo/plugins/<id>/` (del catálogo integrado `pomodoro`, `world-clock`, `countdown`, `habits` o de un directorio local instalado con `nimbo plugins install <ruta>`) debe superar `nimbo plugins validate --strict`: `0` literales `#hex`, `0` canales RGB fijos en `Qt.rgba`/`hsla`/`hsva`, `0` colores por nombre distintos de `"transparent"`, `0` fuentes literales, `0` métodos JS ES2019+ ni emojis, herencia obligatoria de tokens de `NimboTheme`, integración de iconos vectoriales `NimboIcon` vía `theme.nimboIconUrl`, ausencia de marco exterior duplicado sobre `DesktopWidgetFrame` (`NimboWaveVessel`) y validación Qt6 `qmllint`.

---

## 6. Referencia IPC de `Nimbo` (Quickshell)

Todos los controles del shell están expuestos en el manejador nativo `nimbo` bajo la configuración `-c nimbo`:

```bash
quickshell ipc -c nimbo call nimbo <objetivo> [argumento]
```

### Objetivos IPC Disponibles

- **Vistas y Modales Principales:** `toggleLauncher`, `toggleControlCenter`, `toggleSettings`, `setSettingsState <sec> <subTab> <query>`, `togglePerformance`, `toggleWallpapers`, `toggleKeybinds`, `toggleOverview`, `setOverviewState <estado>`, `openMonitor`, `closeMonitor`, `toggleMonitor`, `isMonitorOpen`, `closeAll`, `reloadConfig`.
- **Subpaneles de Sistema (`SystemSubModal` / `panels/*SubPanel.qml`):** `toggleNotifications`, `setNotificationsTab <tab>`, `toggleWifi`, `toggleBluetooth`, `toggleSound`, `toggleKeyboard`, `togglePower`, `toggleCalendar`, `toggleClock`, `toggleFans`.
- **Widgets de Escritorio y Plugins (`DesktopWidgetsLayer`):** `toggleWidget <id>`, `setWidgetState <id> <on|off>`, `resetWidgetsLayout`, `getWidgetsState`, `listPlugins`, `togglePlugin <id>`, `initPlugin <id> <withBar>`.
- **Portapapeles, Emojis y Estudio de Capturas:** `togglePicker`, `toggleClipboard`, `toggleEmojis`, `toggleImagesClipboard`, `openPicker <text|emoji|images>`, `toggleScreenshot`, `screenshotRegion`, `screenshotWindow`, `screenshotFull`, `screenshotVideo`, `stopRecording`, `toggleRecordingPause`, `toggleRecordingHud`, `discardRecording`.
  - *Control de Grabación de Vídeo:* usa `gpu-screen-recorder -ipc` junto a `gsr-cli -ipc` (`set-paused` / `stop` de baja latencia), HUD flotante privado (`RecordingControlOverlay.qml`) excluido de capturas mediante `no_screen_share = true` en Hyprland (`dots/hypr/hyprland/rules.lua`), filtro opcional PipeWire WebRTC DSP (`nimbo_rec_clean_mic`: supresión de ruido/transientes, paso alto y AGC) y amplificador de micrófono escalonado (`+0/+6/+12/+18 dB`).
- **Barra, Marco, Tema y Escritorios:** `toggleTheme`, `setTheme <dark|light>`, `cycleBarPosition`, `setBarPosition <bottom|top|left|right>`, `setBarPreset <island|sumi|frame>`, `toggleScreenFrame`, `toggleAutoHide`, `launchSlot <slotId>`, `launchSlotNew <slotId>`, `toggleSuperDesktop <special|communication|music>`, `moveToSuperDesktop <kind>`, `nextDesktop`, `prevDesktop`, `newDesktop`, `switchDesktop <1..9>`, `moveWindowNextDesktop`, `moveWindowPrevDesktop`, `nextDot`, `prevDot`.
- **Hardware, Audio, Multimedia, Inactividad y Fondos:** `volumeUp`, `volumeDown`, `volumeMute`, `micMute`, `brightnessUp`, `brightnessDown`, `mediaPlayPause`, `mediaNext`, `mediaPrev`, `mediaStop`, `nextWallpaper`, `prevWallpaper`, `toggleWallpaperPause`, `toggleWallpaperMute`, `switchKeyboardLayout`, `toggleDnd`, `clearNotifications`, `activateLatestNotification`, `testNotification <urgency>`, `previewSound <preset>`, `toggleNightLight`, `toggleCaffeine`, `setIdleLockTimeout <seg>`, `setIdleLockBatteryTimeout <seg>`, `setIdleLockAcTimeout <seg>`, `setIdleDimLeadSec <seg>`, `previewPreLockDim`, `setIdleSmartMedia <bool>`, `getIdleLockState`.
- **Sesión y Bloqueo:** `lockSession`, `setLockPreview <modo>`, `previewOsd <modo>`, `lockKeyChanged`, `capsLockChanged`.

> **Política de Seguridad de Bloqueo de Sesión:**
> Por diseño de seguridad, **`lockSession` está expuesto vía IPC**, pero **NO existe ningún método IPC `unlockSession`**. Ningún proceso local sin privilegios puede desbloquear la sesión mediante llamadas IPC. El desbloqueo exige **autenticación interactiva mediante PAM** directamente en `LockScreenModal` (`ext-session-lock-v1`), con `session_lock_xray = false` en Hyprland, botones de apagado/reinicio inhibidos durante el bloqueo y persistencia contra fallos mediante el centinela `$XDG_RUNTIME_DIR/nimbo.lock`.

---

## 7. Objetivos Energéticos y de Hardware

- **Presupuesto de Reposo (`manifests/packages.toml`):** potencia total de paquete APU/CPU **`<= 8.0 W`** (`target_idle_watts_max = 8.0`) y uso de CPU en reposo **`<= 0.5%`** (`target_idle_cpu_percent_max = 0.5`), priorizando sensores reales de paquete (`zenpower`/`k10temp`/`amd_energy`, PPT de `amdgpu` e `intel-rapl`) y descartando sensores espurios como fuentes USB-C PD (`0.0 W`).
- **Preservación Estricta de `D3cold` y Enlace Multi-GPU Determinista:**
  - Sin índices mutables `/dev/dri/card*` en `dots/hypr/hyprland/env.lua`; cuando se requiere fijar explícitamente la GPU primaria EGL en equipos híbridos antes de lanzar el compositor, `nimbo gpu drm-env` genera `AQ_DRM_DEVICES=/dev/dri/by-path/pci-...-card:...` priorizando siempre la iGPU (`0x1002` / `0x8086`) sobre la dGPU (`0x10de`) sin despertarla de `D3cold`.
  - En equipos con GPU única (escritorio o portátil iGPU), `nimbo doctor` informa `N/A (sistema de GPU única)` sin falsas alarmas; en sistemas híbridos, verifica `/sys/class/drm/card*/device/power/runtime_status` y nunca invoca `nvidia-smi` cuando la dGPU está en `"suspended"` (`D3cold`).
- **Arquitectura Cero-Polling y Estabilidad C++ de Quickshell:**
  - Audio impulsado por `Quickshell.Services.Pipewire` (`PwObjectTracker` restringido a `[Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]`, eliminando `pactl | jq`) y descubrimiento XDG de `.desktop`/iconos mediante escáner asíncrono `sh`+`awk` (`iconResolverProc`, `~55ms`, `0` Python) + `Quickshell.iconPath(..., true)` C++ —evitando `Quickshell.DesktopEntries` (afectado por UAF C++ upstream en `desktopentry.cpp:540`), punteros `PwNode*`/`BluetoothDevice*` crudos en arrays JS y llamadas manuales a `gc()`, con descarga diferida de vistas mediante `unloadTimer` (`320ms`) y `retainedOverlays` (`800ms`)—.
  - Precisión dinámica del reloj (`SystemClock.Minutes` en reposo) y control reactivo de `waywallen` desde el socket nativo de eventos de Hyprland hacia D-Bus (`org.waywallen.waywallen.Daemon1` `Pause`/`Resume`/`Mute`/`Unmute`, `0` forks de `hyprctl` y `0` `waywallen-hyprctl-shim`).

---

## 8. Licencia

Distribuido bajo licencia **MIT** — consulta [`LICENSE`](./LICENSE).
