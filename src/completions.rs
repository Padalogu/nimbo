use crate::codec::json_escape;
use crate::schema::{NIMBO_SCHEMA, SchemaKind};
use crate::wallpaper::CURATED_SCHEMES;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CompletionShell {
    Zsh,
    Bash,
    Fish,
}

impl CompletionShell {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Zsh => "zsh",
            Self::Bash => "bash",
            Self::Fish => "fish",
        }
    }

    pub fn parse(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "zsh" => Some(Self::Zsh),
            "bash" => Some(Self::Bash),
            "fish" => Some(Self::Fish),
            _ => None,
        }
    }
}

pub const TOP_COMMANDS: &[(&str, &str)] = &[
    (
        "doctor",
        "Audita sistema, CPU/iGPU/dGPU, RAM del shell, Btrfs y repara incidencias",
    ),
    (
        "pkgs",
        "Muestra o verifica el plan de paquetes nativos en manifests/packages.toml",
    ),
    (
        "link",
        "Enlaza transaccionalmente los módulos de dots/ con rollback",
    ),
    (
        "unlink",
        "Desenlaza de forma segura symlinks de repo_root y restaura backups",
    ),
    (
        "config",
        "Consulta, valida y modifica claves del esquema declarativo de Nimbo",
    ),
    (
        "theme",
        "Gestiona tema claro/oscuro, acento, esquemas curados y apps satélite",
    ),
    (
        "wallpaper",
        "Gestiona fondos de Steam Wallpaper Engine (waywallen) y estáticos",
    ),
    (
        "gpu",
        "Resuelve topología determinista /dev/dri/by-path preservando D3cold",
    ),
    (
        "picker",
        "Consulta historial de portapapeles con miniaturas y buscador de emojis",
    ),
    (
        "sound-fx",
        "Sintetiza y reproduce efectos sonoros WAV 48kHz de notificaciones",
    ),
    (
        "biometric",
        "Gestiona paquetes, hardware y registro biométrico (fprintd/Howdy)",
    ),
    (
        "caps",
        "Consulta o regenera la caché de capacidades y binarios en RAM",
    ),
    (
        "spectrum",
        "Analizador FFT PipeWire en tiempo real (NDJSON)",
    ),
    (
        "plugins",
        "Lista, instala y valida plugins QML 100% NimboTheme en ~/.config/nimbo/plugins",
    ),
    (
        "hooks",
        "Audita, inicializa y ejecuta hooks seguros en ~/.config/nimbo/hooks",
    ),
    (
        "monitor",
        "Telemetría nativa PSI, optimización a 1 clic y señales seguras de procesos",
    ),
    (
        "greeter",
        "Sincroniza, previsualiza e instala el tema SDDM Qt6 Marea Viva de Nimbo",
    ),
    (
        "update",
        "Actualización segura del entorno Nimbo con backup local y snapshots Btrfs",
    ),
    (
        "refresh-config",
        "Sincroniza claves nuevas en nimbo.conf y marca bloque usuario en hypr-user.lua",
    ),
    (
        "snapshot",
        "Gestiona snapshots Btrfs con snapper y backups locales de configuración",
    ),
    (
        "install",
        "Ejecuta el instalador interactivo TUI guiado o despliegue no interactivo",
    ),
    (
        "completions",
        "Genera scripts de autocompletado nativo para zsh, bash o fish",
    ),
    (
        "help",
        "Muestra la ayuda general de comandos de nimbo",
    ),
];

const PKGS_MODULES: &[&str] = &["core", "shell_ui", "theming", "cli_suite", "optional_cli"];

const LINK_MODULES: &[&str] = &[
    "hypr",
    "quickshell",
    "matugen",
    "kitty",
    "nvim",
    "yazi",
    "starship",
    "zsh",
    "nimbo",
    "nimbo-emojis",
    "wallpapers",
    "gtk3-settings",
    "gtk3-css",
    "gtk4-settings",
    "gtk4-css",
    "qt6ct-conf",
    "qt6ct-colors",
    "btop",
    "fastfetch",
    "fastfetch-logo",
    "nimbo-monitor-bin",
    "nimbo-monitor-desktop",
];

const SOUND_PRESETS: &[&str] = &[
    "crystal", "chime", "droplet", "pulse", "urgent", "radar", "system", "custom",
];

const HOOK_EVENTS: &[&str] = &["theme-set", "wallpaper-set", "post-update"];
const PLUGIN_TEMPLATES: &[&str] = &["pomodoro", "world-clock", "countdown", "habits"];

pub fn parse_completions_args(sub_args: &[String]) -> Result<CompletionShell, String> {
    let mut shell: Option<CompletionShell> = None;
    for arg in sub_args {
        let trimmed = arg.trim();
        if trimmed.starts_with('-') {
            return Err(format!("Opción desconocida para completions: '{trimmed}'"));
        }
        if shell.is_some() {
            return Err(format!(
                "Argumento inesperado '{trimmed}'. Uso: nimbo completions <zsh|bash|fish>"
            ));
        }
        let parsed = CompletionShell::parse(trimmed).ok_or_else(|| {
            format!("Shell no soportado '{trimmed}'. Valores permitidos: zsh, bash, fish")
        })?;
        shell = Some(parsed);
    }

    shell.ok_or_else(|| {
        "Se requiere indicar el shell: zsh, bash o fish. Ejemplo: nimbo completions zsh"
            .to_string()
    })
}

pub fn run_completions_cli(shell: CompletionShell, json: bool) {
    let script = render_completion(shell);
    if json {
        println!(
            "{{\"ok\":true,\"shell\":\"{}\",\"script\":\"{}\"}}",
            shell.as_str(),
            json_escape(&script)
        );
    } else {
        print!("{script}");
    }
}

pub fn render_completion(shell: CompletionShell) -> String {
    match shell {
        CompletionShell::Zsh => render_zsh(),
        CompletionShell::Bash => render_bash(),
        CompletionShell::Fish => render_fish(),
    }
}

fn sanitize_desc(raw: &str) -> String {
    raw.replace(['\n', '\r', '\t'], " ")
        .replace('\'', "\"")
        .replace(':', " -")
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
}

fn format_scheme_entries_zsh() -> String {
    let mut out = String::new();
    out.push_str("        'list:Lista todos los esquemas cromáticos disponibles'\n");
    out.push_str("        'dynamic:Activa extracción cromática dinámica desde el fondo'\n");
    out.push_str("        'custom:Mantiene el color de acento manual actual'\n");
    for s in CURATED_SCHEMES {
        let desc = sanitize_desc(&format!("{} ({})", s.label, s.subtitle));
        out.push_str(&format!("        '{}:{}'\n", s.id, desc));
    }
    out
}

fn format_schema_entries_zsh() -> String {
    let mut out = String::new();
    for entry in NIMBO_SCHEMA {
        let id = entry.scoped_id();
        let desc = sanitize_desc(entry.description);
        out.push_str(&format!("        '{id}:{desc}'\n"));
    }
    out
}

fn format_schema_value_cases_zsh() -> String {
    let mut clean = String::new();
    for entry in NIMBO_SCHEMA {
        let id = entry.scoped_id();
        match entry.kind {
            SchemaKind::Bool => {
                clean.push_str(&format!(
                    "                    {id}) compadd -- true false ;;\n"
                ));
            }
            SchemaKind::Enum(vals) => {
                let joined = vals.join(" ");
                clean.push_str(&format!(
                    "                    {id}) compadd -- {joined} ;;\n"
                ));
            }
            _ => {}
        }
    }
    clean
}

fn render_zsh() -> String {
    let mut top_cmds = String::new();
    for (cmd, desc) in TOP_COMMANDS {
        top_cmds.push_str(&format!("        '{cmd}:{}'\n", sanitize_desc(desc)));
    }

    let pkgs_mods = PKGS_MODULES.join(" ");
    let link_mods = LINK_MODULES.join(" ");
    let sound_presets = SOUND_PRESETS.join(" ");
    let hook_events = HOOK_EVENTS.join(" ");
    let plugin_templates = PLUGIN_TEMPLATES.join(" ");
    let scheme_ids_zsh = CURATED_SCHEMES
        .iter()
        .map(|s| s.id)
        .collect::<Vec<_>>()
        .join(" ");
    let scheme_entries = format_scheme_entries_zsh();
    let schema_entries = format_schema_entries_zsh();
    let schema_val_cases = format_schema_value_cases_zsh();

    format!(
        r#"#compdef nimbo

_nimbo() {{
    emulate -L zsh
    setopt extended_glob

    local cur="${{words[CURRENT]:-}}"
    local prev="${{words[CURRENT-1]:-}}"
    local -a pos_words
    local i=2
    while (( i < CURRENT )); do
        case "${{words[i]}}" in
            --json|--fix|--raw|--check|--dry-run|--explain|--no-reload|--no-hooks|--refresh|--bar|--enable|--force|--strict|--no-qmllint|--critical|--sync|--keep-pkg|--no-pull|--no-build|--no-link|--no-pkgs|--skip-pkgs|--install-pkgs|--skip-link|--skip-refresh|--no-refresh|--no-snapshot|--no-backup|--no-completions|--enable-plugins|--with-greeter|--detect-apps|--no-detect-apps|--non-interactive|--sync-apps|--allow-dirty|--nimbo-only|--important|--confirm|--yes|-y|--help|-h)
                ;;
            --module|-m|--modules|--limit|-n|--volume|-v|--custom|--bins|--fps|--frames|--sort|--interval-ms|--pid|--sig|--action|--nice|--profile|--value|--remote|--branch|--config|-c|--description|-d|--type|--pre|--cleanup|--mode|--id|--template|-t|--drop-in|--timeout-ms|--event|--theme|--scheme|--plugins|--hooks)
                (( i++ ))
                ;;
            -*)
                ;;
            *)
                pos_words+=("${{words[i]}}")
                ;;
        esac
        (( i++ ))
    done

    case "$prev" in
        --module|-m)
            compadd -- {pkgs_mods}
            return
            ;;
        --custom)
            _files
            return
            ;;
        --sort)
            compadd -- cpu rss pid name
            return
            ;;
        --sig)
            compadd -- TERM KILL INT STOP CONT
            return
            ;;
        --action)
            compadd -- analyze eco restore power-profile
            return
            ;;
        --profile|--value)
            compadd -- power-saver balanced performance
            return
            ;;
        --type)
            compadd -- single pre post
            return
            ;;
        --cleanup)
            compadd -- number timeline empty-pre-post none
            return
            ;;
        --mode)
            compadd -- auto undochange native
            return
            ;;
        --config|-c)
            compadd -- root home
            return
            ;;
        --template|-t)
            compadd -- {plugin_templates}
            return
            ;;
        --event)
            compadd -- {hook_events}
            return
            ;;
        --theme)
            compadd -- dark light
            return
            ;;
        --scheme)
            compadd -- dynamic custom {scheme_ids_zsh}
            return
            ;;
        --modules)
            compadd -- {pkgs_mods}
            return
            ;;
        --plugins)
            compadd -- {plugin_templates}
            return
            ;;
        --hooks)
            compadd -- {hook_events} all
            return
            ;;
    esac

    if (( ${{#pos_words}} == 0 )); then
        if [[ "$cur" == -* ]]; then
            compadd -- --json --help -h
            return
        fi
        local -a cmds
        cmds=(
{top_cmds}        )
        _describe -t commands 'comando nimbo' cmds
        return
    fi

    local cmd="${{pos_words[1]}}"
    case "$cmd" in
        doctor|status)
            compadd -- --fix --json
            ;;
        pkgs)
            if [[ "$cur" == -* ]]; then
                compadd -- --module -m --raw --check --json
            else
                compadd -- check {pkgs_mods}
            fi
            ;;
        link|unlink)
            if [[ "$cur" == -* ]]; then
                compadd -- --dry-run --json
            else
                compadd -- {link_mods}
            fi
            ;;
        config|cfg)
            if (( ${{#pos_words}} == 1 )); then
                if [[ "$cur" == -* ]]; then
                    compadd -- --explain --no-reload --json
                else
                    local -a subcmds
                    subcmds=(
                        'list:Lista todas las claves del esquema declarativo'
                        'get:Obtiene el valor efectivo y procedencia de una clave'
                        'set:Valida y actualiza una clave en nimbo.conf'
                        'reset:Restaura una clave a su valor por defecto'
                        'refresh:Sincroniza claves nuevas preservando personalizaciones'
                        'sync-apps:Sincroniza navegador y gestor predeterminados con XDG MIME y Hyprland'
                    )
                    _describe -t subcommands 'subcomando config' subcmds
                fi
            elif (( ${{#pos_words}} == 2 )) && [[ "${{pos_words[2]}}" == (get|set|reset) ]]; then
                if [[ "$cur" == -* ]]; then
                    compadd -- --explain --no-reload --json
                else
                    local -a schema_keys
                    schema_keys=(
{schema_entries}                    )
                    _describe -t schema-keys 'clave del esquema Nimbo' schema_keys
                fi
            elif (( ${{#pos_words}} == 3 )) && [[ "${{pos_words[2]}}" == "set" ]]; then
                if [[ "$cur" == -* ]]; then
                    compadd -- --no-reload --json
                else
                    case "${{pos_words[3]}}" in
{schema_val_cases}                        *) ;;
                    esac
                fi
            elif [[ "$cur" == -* ]]; then
                compadd -- --explain --no-reload --no-hooks --json
            fi
            ;;
        theme|nimbo)
            if (( ${{#pos_words}} == 1 )); then
                if [[ "$cur" == -* ]]; then
                    compadd -- --explain --no-reload --no-hooks --json
                else
                    local -a tsub
                    tsub=(
                        'status:Inspecciona el tema y procedencia por capas'
                        'scheme:Lista o aplica un esquema cromático curado'
                        'light:Cambia a modo claro'
                        'dark:Cambia a modo oscuro'
                        'toggle:Alterna entre modo oscuro y claro'
                        'accent:Define un acento hexadecimal #RRGGBB'
                        'position:Mueve NimboBar a un borde de pantalla'
                        'bubble:Activa o desactiva la burbuja elevada'
                        'sync-apps:Sincroniza Kitty, Neovim, GTK, Qt6ct y Greeter'
                    )
                    _describe -t subcommands 'subcomando theme' tsub
                fi
            elif (( ${{#pos_words}} == 2 )); then
                case "${{pos_words[2]}}" in
                    scheme)
                        local -a schemes
                        schemes=(
{scheme_entries}                        )
                        _describe -t schemes 'esquema cromático' schemes
                        ;;
                    position)
                        compadd -- bottom top left right
                        ;;
                    bubble)
                        compadd -- on off
                        ;;
                    *)
                        compadd -- --explain --no-reload --no-hooks --json
                        ;;
                esac
            elif [[ "$cur" == -* ]]; then
                compadd -- --explain --no-reload --no-hooks --json
            fi
            ;;
        wallpaper|wall)
            if (( ${{#pos_words}} == 1 )); then
                if [[ "$cur" == -* ]]; then
                    compadd -- --no-reload --no-hooks --json
                else
                    local -a wsub
                    wsub=(
                        'catalog:Lista escenas waywallen y fondos estáticos'
                        'list:Alias de catalog'
                        'status:Estado actual de waywallen y fondo activo'
                        'apply:Aplica escena waywallen o imagen estática'
                        'restore:Restaura el fondo configurado al iniciar sesión'
                        'control:Control en vivo del demonio waywallen'
                        'palette:Extrae paleta cromática perceptual PPM P6'
                        'stop:Detiene el demonio waywallen'
                        'enforce-thermal:Aplica política térmica en waywallen'
                    )
                    _describe -t subcommands 'subcomando wallpaper' wsub
                fi
            elif (( ${{#pos_words}} == 2 )); then
                case "${{pos_words[2]}}" in
                    control)
                        compadd -- pause resume mute unmute rescan fps
                        ;;
                    apply|palette)
                        _files
                        ;;
                    *)
                        compadd -- --no-reload --json
                        ;;
                esac
            elif [[ "$cur" == -* ]]; then
                compadd -- --no-reload --json
            fi
            ;;
        gpu)
            compadd -- status drm-env --json
            ;;
        picker)
            if (( ${{#pos_words}} == 1 )); then
                compadd -- clipboard emojis --limit -n --json
            else
                compadd -- --limit -n --json
            fi
            ;;
        sound-fx|sfx)
            if (( ${{#pos_words}} == 1 )); then
                compadd -- play list ensure --volume -v --custom --critical --sync --json
            elif (( ${{#pos_words}} == 2 )) && [[ "${{pos_words[2]}}" == "play" ]]; then
                compadd -- {sound_presets} --volume -v --custom --critical --sync --json
            else
                compadd -- --volume -v --custom --critical --sync --json
            fi
            ;;
        biometric|bio)
            if (( ${{#pos_words}} == 1 )); then
                compadd -- status enable disable enroll --dry-run --keep-pkg --no-reload --json
            elif (( ${{#pos_words}} == 2 )) && [[ "${{pos_words[2]}}" == (enable|disable|enroll|install|remove|uninstall) ]]; then
                compadd -- fprint howdy --dry-run --keep-pkg --no-reload --json
            else
                compadd -- --dry-run --keep-pkg --no-reload --json
            fi
            ;;
        caps)
            compadd -- --refresh --json
            ;;
        spectrum|audio-spectrum)
            compadd -- --bins --fps --frames --raw
            ;;
        plugins|plugin)
            if (( ${{#pos_words}} == 1 )); then
                if [[ "$cur" == -* ]]; then
                    compadd -- --json
                else
                    local -a psub
                    psub=(
                        'list:Lista plugins instalados y estado del contrato visual'
                        'catalog:Lista los 4 plugins nativos 100% NimboTheme'
                        'install:Instala una plantilla del catálogo o directorio local validado'
                        'init:Crea una nueva plantilla de plugin QML'
                        'enable:Habilita un plugin validado en widgets.enabled_plugins'
                        'disable:Deshabilita un plugin en widgets.enabled_plugins'
                        'validate:Valida contrato visual 0 #hex y Qt6 qmllint'
                    )
                    _describe -t subcommands 'subcomando plugins' psub
                fi
            elif (( ${{#pos_words}} == 2 )); then
                case "${{pos_words[2]}}" in
                    install|add)
                        compadd -- {plugin_templates} --id --bar --enable --force --dry-run --no-qmllint --no-reload --json
                        _files -/
                        ;;
                    init)
                        compadd -- {plugin_templates} --template -t --bar --force --dry-run --json
                        ;;
                    validate|lint|check)
                        compadd -- --strict --no-qmllint --json
                        _files -/
                        ;;
                    enable|on|disable|off)
                        compadd -- --no-reload --json
                        ;;
                    *)
                        compadd -- --json
                        ;;
                esac
            elif [[ "$cur" == -* ]]; then
                compadd -- --id --template -t --bar --enable --force --dry-run --strict --no-qmllint --no-reload --json
            fi
            ;;
        hooks|hook)
            if (( ${{#pos_words}} == 1 )); then
                if [[ "$cur" == -* ]]; then
                    compadd -- --json
                else
                    local -a hsub
                    hsub=(
                        'status:Lista y audita permisos/seguridad de hooks configurados'
                        'list:Alias de status'
                        'init:Genera plantillas ejecutables 0755 seguras'
                        'run:Ejecuta los hooks listos de un evento con timeout'
                        'test:Ejecuta hooks de prueba con NIMBO_HOOK_TEST=1'
                    )
                    _describe -t subcommands 'subcomando hooks' hsub
                fi
            elif (( ${{#pos_words}} == 2 )); then
                case "${{pos_words[2]}}" in
                    init)
                        compadd -- {hook_events} all --drop-in --force --dry-run --json
                        ;;
                    run|test)
                        compadd -- {hook_events} --dry-run --timeout-ms --event --json
                        ;;
                    status|list|ls)
                        compadd -- {hook_events} --json
                        ;;
                    *)
                        compadd -- --json
                        ;;
                esac
            elif [[ "$cur" == -* ]]; then
                compadd -- --drop-in --force --dry-run --timeout-ms --event --json
            fi
            ;;
        monitor|sysmon)
            if (( ${{#pos_words}} == 1 )); then
                compadd -- snapshot stream signal optimize help --limit -n --sort --json
            else
                case "${{pos_words[2]}}" in
                    snapshot|snap)
                        compadd -- --limit -n --sort --json
                        ;;
                    stream|watch)
                        compadd -- --interval-ms --limit -n --sort --json
                        ;;
                    signal|kill)
                        compadd -- --pid --sig --json
                        ;;
                    optimize|opt)
                        compadd -- --action --pid --nice --profile --value --json
                        ;;
                    *)
                        compadd -- --json
                        ;;
                esac
            fi
            ;;
        greeter|sddm)
            compadd -- status sync preview install uninstall --dry-run --json
            ;;
        update|upgrade)
            compadd -- --dry-run --check --no-pull --no-build --no-link --no-refresh --no-snapshot --no-reload --no-hooks --allow-dirty --remote --branch --json
            ;;
        refresh-config|refresh)
            compadd -- --dry-run --check --no-backup --no-reload --sync-apps --json
            ;;
        snapshot|snap|snapshots)
            if (( ${{#pos_words}} == 1 )); then
                if [[ "$cur" == -* ]]; then
                    compadd -- --config -c --json
                else
                    local -a ssub
                    ssub=(
                        'status:Inspecciona Btrfs, configuración snapper y backups locales'
                        'list:Lista instantáneas snapper del sistema'
                        'create:Crea instantánea snapper etiquetada como nimbo'
                        'diff:Compara archivos cambiados entre dos snapshots'
                        'rollback:Previsualiza o ejecuta rollback seguro con snapshot previo'
                        'backups:Lista o restaura respaldos locales en ~/.local/state/nimbo/backups'
                    )
                    _describe -t subcommands 'subcomando snapshot' ssub
                fi
            elif (( ${{#pos_words}} == 2 )) && [[ "${{pos_words[2]}}" == (backups|backup) ]]; then
                compadd -- list restore --dry-run --confirm --yes --no-reload --json
            else
                case "${{pos_words[2]}}" in
                    list|ls)
                        compadd -- --nimbo-only --limit -n --config -c --json
                        ;;
                    create)
                        compadd -- --description -d --type --pre --cleanup --important --dry-run --config -c --json
                        ;;
                    diff|changes)
                        compadd -- --limit -n --config -c --json
                        ;;
                    rollback|restore)
                        compadd -- --mode --confirm --yes --dry-run --config -c --json
                        ;;
                    backups|backup)
                        compadd -- --dry-run --confirm --yes --no-reload --json
                        ;;
                    *)
                        compadd -- --config -c --json
                        ;;
                esac
            fi
            ;;
        install|installer|setup)
            compadd -- --dry-run --check --non-interactive --yes -y --modules --skip-pkgs --install-pkgs --skip-link --skip-refresh --no-backup --no-snapshot --no-reload --no-completions --theme --scheme --plugins --enable-plugins --hooks --with-greeter --detect-apps --no-detect-apps --force --json --help -h
            ;;
        completions|completion)
            compadd -- zsh bash fish --json
            ;;
    esac
}}

if [[ "${{zsh_eval_context[-1]:-}}" == "loadautofunc" ]]; then
    _nimbo "$@"
elif (( $+functions[compdef] )); then
    compdef _nimbo nimbo
fi
"#
    )
}

fn format_schema_value_cases_bash() -> String {
    let mut out = String::new();
    for entry in NIMBO_SCHEMA {
        let id = entry.scoped_id();
        match entry.kind {
            SchemaKind::Bool => {
                out.push_str(&format!(
                    "                        {id}) COMPREPLY=( $(compgen -W \"true false\" -- \"$cur\") ) ;;\n"
                ));
            }
            SchemaKind::Enum(vals) => {
                let joined = vals.join(" ");
                out.push_str(&format!(
                    "                        {id}) COMPREPLY=( $(compgen -W \"{joined}\" -- \"$cur\") ) ;;\n"
                ));
            }
            _ => {}
        }
    }
    out
}

fn render_bash() -> String {
    let top_words = TOP_COMMANDS
        .iter()
        .map(|(c, _)| *c)
        .collect::<Vec<_>>()
        .join(" ");
    let pkgs_mods = PKGS_MODULES.join(" ");
    let link_mods = LINK_MODULES.join(" ");
    let sound_presets = SOUND_PRESETS.join(" ");
    let hook_events = HOOK_EVENTS.join(" ");
    let plugin_templates = PLUGIN_TEMPLATES.join(" ");
    let schema_words = NIMBO_SCHEMA
        .iter()
        .map(|e| e.scoped_id())
        .collect::<Vec<_>>()
        .join(" ");
    let scheme_ids_bash = CURATED_SCHEMES
        .iter()
        .map(|s| s.id)
        .collect::<Vec<_>>()
        .join(" ");
    let scheme_words = std::iter::once("list")
        .chain(std::iter::once("dynamic"))
        .chain(std::iter::once("custom"))
        .chain(CURATED_SCHEMES.iter().map(|s| s.id))
        .collect::<Vec<_>>()
        .join(" ");
    let schema_val_cases = format_schema_value_cases_bash();

    format!(
        r#"# Completado Bash para nimbo

_nimbo_completions() {{
    local cur prev
    cur="${{COMP_WORDS[COMP_CWORD]}}"
    prev=""
    if (( COMP_CWORD > 0 )); then
        prev="${{COMP_WORDS[COMP_CWORD-1]}}"
    fi

    case "$prev" in
        --module|-m)
            COMPREPLY=( $(compgen -W "{pkgs_mods}" -- "$cur") )
            return 0
            ;;
        --custom)
            COMPREPLY=( $(compgen -f -- "$cur") )
            return 0
            ;;
        --sort)
            COMPREPLY=( $(compgen -W "cpu rss pid name" -- "$cur") )
            return 0
            ;;
        --sig)
            COMPREPLY=( $(compgen -W "TERM KILL INT STOP CONT" -- "$cur") )
            return 0
            ;;
        --action)
            COMPREPLY=( $(compgen -W "analyze eco restore power-profile" -- "$cur") )
            return 0
            ;;
        --profile|--value)
            COMPREPLY=( $(compgen -W "power-saver balanced performance" -- "$cur") )
            return 0
            ;;
        --type)
            COMPREPLY=( $(compgen -W "single pre post" -- "$cur") )
            return 0
            ;;
        --cleanup)
            COMPREPLY=( $(compgen -W "number timeline empty-pre-post none" -- "$cur") )
            return 0
            ;;
        --mode)
            COMPREPLY=( $(compgen -W "auto undochange native" -- "$cur") )
            return 0
            ;;
        --config|-c)
            COMPREPLY=( $(compgen -W "root home" -- "$cur") )
            return 0
            ;;
        --template|-t)
            COMPREPLY=( $(compgen -W "{plugin_templates}" -- "$cur") )
            return 0
            ;;
        --event)
            COMPREPLY=( $(compgen -W "{hook_events}" -- "$cur") )
            return 0
            ;;
        --theme)
            COMPREPLY=( $(compgen -W "dark light" -- "$cur") )
            return 0
            ;;
        --scheme)
            COMPREPLY=( $(compgen -W "dynamic custom {scheme_ids_bash}" -- "$cur") )
            return 0
            ;;
        --modules)
            COMPREPLY=( $(compgen -W "{pkgs_mods}" -- "$cur") )
            return 0
            ;;
        --plugins)
            COMPREPLY=( $(compgen -W "{plugin_templates}" -- "$cur") )
            return 0
            ;;
        --hooks)
            COMPREPLY=( $(compgen -W "{hook_events} all" -- "$cur") )
            return 0
            ;;
    esac

    local -a pos_words=()
    local i=1
    while (( i < COMP_CWORD )); do
        case "${{COMP_WORDS[i]}}" in
            --json|--fix|--raw|--check|--dry-run|--explain|--no-reload|--no-hooks|--refresh|--bar|--enable|--force|--strict|--no-qmllint|--critical|--sync|--keep-pkg|--no-pull|--no-build|--no-link|--no-pkgs|--skip-pkgs|--install-pkgs|--skip-link|--skip-refresh|--no-refresh|--no-snapshot|--no-backup|--no-completions|--enable-plugins|--with-greeter|--detect-apps|--no-detect-apps|--non-interactive|--sync-apps|--allow-dirty|--nimbo-only|--important|--confirm|--yes|-y|--help|-h)
                ;;
            --module|-m|--modules|--limit|-n|--volume|-v|--custom|--bins|--fps|--frames|--sort|--interval-ms|--pid|--sig|--action|--nice|--profile|--value|--remote|--branch|--config|-c|--description|-d|--type|--pre|--cleanup|--mode|--id|--template|-t|--drop-in|--timeout-ms|--event|--theme|--scheme|--plugins|--hooks)
                (( i++ ))
                ;;
            -*)
                ;;
            *)
                pos_words+=("${{COMP_WORDS[i]}}")
                ;;
        esac
        (( i++ ))
    done

    if (( ${{#pos_words[@]}} == 0 )); then
        if [[ "$cur" == -* ]]; then
            COMPREPLY=( $(compgen -W "--json --help -h" -- "$cur") )
        else
            COMPREPLY=( $(compgen -W "{top_words}" -- "$cur") )
        fi
        return 0
    fi

    local cmd="${{pos_words[0]}}"
    case "$cmd" in
        doctor|status)
            COMPREPLY=( $(compgen -W "--fix --json" -- "$cur") )
            ;;
        pkgs)
            if [[ "$cur" == -* ]]; then
                COMPREPLY=( $(compgen -W "--module -m --raw --check --json" -- "$cur") )
            else
                COMPREPLY=( $(compgen -W "check {pkgs_mods}" -- "$cur") )
            fi
            ;;
        link|unlink)
            if [[ "$cur" == -* ]]; then
                COMPREPLY=( $(compgen -W "--dry-run --json" -- "$cur") )
            else
                COMPREPLY=( $(compgen -W "{link_mods}" -- "$cur") )
            fi
            ;;
        config|cfg)
            if (( ${{#pos_words[@]}} == 1 )); then
                if [[ "$cur" == -* ]]; then
                    COMPREPLY=( $(compgen -W "--explain --no-reload --no-hooks --json" -- "$cur") )
                else
                    COMPREPLY=( $(compgen -W "list get set reset refresh sync-apps" -- "$cur") )
                fi
            elif (( ${{#pos_words[@]}} == 2 )) && [[ "${{pos_words[1]}}" =~ ^(get|set|reset)$ ]]; then
                COMPREPLY=( $(compgen -W "{schema_words}" -- "$cur") )
            elif (( ${{#pos_words[@]}} == 3 )) && [[ "${{pos_words[1]}}" == "set" ]]; then
                case "${{pos_words[2]}}" in
{schema_val_cases}                    *) ;;
                esac
            else
                COMPREPLY=( $(compgen -W "--explain --no-reload --no-hooks --json" -- "$cur") )
            fi
            ;;
        theme|nimbo)
            if (( ${{#pos_words[@]}} == 1 )); then
                if [[ "$cur" == -* ]]; then
                    COMPREPLY=( $(compgen -W "--explain --no-reload --no-hooks --json" -- "$cur") )
                else
                    COMPREPLY=( $(compgen -W "status scheme light dark toggle accent position bubble sync-apps" -- "$cur") )
                fi
            elif (( ${{#pos_words[@]}} == 2 )); then
                case "${{pos_words[1]}}" in
                    scheme) COMPREPLY=( $(compgen -W "{scheme_words}" -- "$cur") ) ;;
                    position) COMPREPLY=( $(compgen -W "bottom top left right" -- "$cur") ) ;;
                    bubble) COMPREPLY=( $(compgen -W "on off" -- "$cur") ) ;;
                    *) COMPREPLY=( $(compgen -W "--explain --no-reload --no-hooks --json" -- "$cur") ) ;;
                esac
            else
                COMPREPLY=( $(compgen -W "--explain --no-reload --no-hooks --json" -- "$cur") )
            fi
            ;;
        wallpaper|wall)
            if (( ${{#pos_words[@]}} == 1 )); then
                COMPREPLY=( $(compgen -W "catalog list status apply restore control palette stop enforce-thermal --no-reload --no-hooks --json" -- "$cur") )
            elif (( ${{#pos_words[@]}} == 2 )); then
                case "${{pos_words[1]}}" in
                    control) COMPREPLY=( $(compgen -W "pause resume mute unmute rescan fps" -- "$cur") ) ;;
                    apply|palette) COMPREPLY=( $(compgen -f -- "$cur") ) ;;
                    *) COMPREPLY=( $(compgen -W "--no-reload --no-hooks --json" -- "$cur") ) ;;
                esac
            else
                COMPREPLY=( $(compgen -W "--no-reload --no-hooks --json" -- "$cur") )
            fi
            ;;
        gpu)
            COMPREPLY=( $(compgen -W "status drm-env --json" -- "$cur") )
            ;;
        picker)
            COMPREPLY=( $(compgen -W "clipboard emojis --limit -n --json" -- "$cur") )
            ;;
        sound-fx|sfx)
            if (( ${{#pos_words[@]}} == 1 )); then
                COMPREPLY=( $(compgen -W "play list ensure --volume -v --custom --critical --sync --json" -- "$cur") )
            elif (( ${{#pos_words[@]}} == 2 )) && [[ "${{pos_words[1]}}" == "play" ]]; then
                COMPREPLY=( $(compgen -W "{sound_presets} --volume -v --custom --critical --sync --json" -- "$cur") )
            else
                COMPREPLY=( $(compgen -W "--volume -v --custom --critical --sync --json" -- "$cur") )
            fi
            ;;
        biometric|bio)
            if (( ${{#pos_words[@]}} == 1 )); then
                COMPREPLY=( $(compgen -W "status enable disable enroll --dry-run --keep-pkg --no-reload --json" -- "$cur") )
            elif (( ${{#pos_words[@]}} == 2 )); then
                COMPREPLY=( $(compgen -W "fprint howdy --dry-run --keep-pkg --no-reload --json" -- "$cur") )
            else
                COMPREPLY=( $(compgen -W "--dry-run --keep-pkg --no-reload --json" -- "$cur") )
            fi
            ;;
        caps)
            COMPREPLY=( $(compgen -W "--refresh --json" -- "$cur") )
            ;;
        spectrum|audio-spectrum)
            COMPREPLY=( $(compgen -W "--bins --fps --frames --raw" -- "$cur") )
            ;;
        plugins|plugin)
            if (( ${{#pos_words[@]}} == 1 )); then
                COMPREPLY=( $(compgen -W "list catalog install init enable disable validate --json" -- "$cur") )
            elif (( ${{#pos_words[@]}} == 2 )) && [[ "${{pos_words[1]}}" =~ ^(install|add|init)$ ]]; then
                COMPREPLY=( $(compgen -W "{plugin_templates} --id --template -t --bar --enable --force --dry-run --no-qmllint --no-reload --json" -- "$cur") )
            else
                COMPREPLY=( $(compgen -W "--id --template -t --bar --enable --force --dry-run --strict --no-qmllint --no-reload --json" -- "$cur") )
            fi
            ;;
        hooks|hook)
            if (( ${{#pos_words[@]}} == 1 )); then
                COMPREPLY=( $(compgen -W "status list init run test --json" -- "$cur") )
            elif (( ${{#pos_words[@]}} == 2 )); then
                case "${{pos_words[1]}}" in
                    init) COMPREPLY=( $(compgen -W "{hook_events} all --drop-in --force --dry-run --json" -- "$cur") ) ;;
                    run|test) COMPREPLY=( $(compgen -W "{hook_events} --dry-run --timeout-ms --event --json" -- "$cur") ) ;;
                    *) COMPREPLY=( $(compgen -W "{hook_events} --json" -- "$cur") ) ;;
                esac
            else
                COMPREPLY=( $(compgen -W "--drop-in --force --dry-run --timeout-ms --event --json" -- "$cur") )
            fi
            ;;
        monitor|sysmon)
            if (( ${{#pos_words[@]}} == 1 )); then
                COMPREPLY=( $(compgen -W "snapshot stream signal optimize help --limit -n --sort --json" -- "$cur") )
            else
                case "${{pos_words[1]}}" in
                    snapshot|snap) COMPREPLY=( $(compgen -W "--limit -n --sort --json" -- "$cur") ) ;;
                    stream|watch) COMPREPLY=( $(compgen -W "--interval-ms --limit -n --sort --json" -- "$cur") ) ;;
                    signal|kill) COMPREPLY=( $(compgen -W "--pid --sig --json" -- "$cur") ) ;;
                    optimize|opt) COMPREPLY=( $(compgen -W "--action --pid --nice --profile --value --json" -- "$cur") ) ;;
                    *) COMPREPLY=( $(compgen -W "--json" -- "$cur") ) ;;
                esac
            fi
            ;;
        greeter|sddm)
            COMPREPLY=( $(compgen -W "status sync preview install uninstall --dry-run --json" -- "$cur") )
            ;;
        update|upgrade)
            COMPREPLY=( $(compgen -W "--dry-run --check --no-pull --no-build --no-link --no-refresh --no-snapshot --no-reload --no-hooks --allow-dirty --remote --branch --json" -- "$cur") )
            ;;
        refresh-config|refresh)
            COMPREPLY=( $(compgen -W "--dry-run --check --no-backup --no-reload --sync-apps --json" -- "$cur") )
            ;;
        snapshot|snap|snapshots)
            if (( ${{#pos_words[@]}} == 1 )); then
                COMPREPLY=( $(compgen -W "status list create diff rollback backups --config -c --json" -- "$cur") )
            elif (( ${{#pos_words[@]}} == 2 )) && [[ "${{pos_words[1]}}" =~ ^(backups|backup)$ ]]; then
                COMPREPLY=( $(compgen -W "list restore --dry-run --confirm --yes --no-reload --json" -- "$cur") )
            else
                case "${{pos_words[1]}}" in
                    list|ls) COMPREPLY=( $(compgen -W "--nimbo-only --limit -n --config -c --json" -- "$cur") ) ;;
                    create) COMPREPLY=( $(compgen -W "--description -d --type --pre --cleanup --important --dry-run --config -c --json" -- "$cur") ) ;;
                    diff|changes) COMPREPLY=( $(compgen -W "--limit -n --config -c --json" -- "$cur") ) ;;
                    rollback|restore) COMPREPLY=( $(compgen -W "--mode --confirm --yes --dry-run --config -c --json" -- "$cur") ) ;;
                    backups|backup) COMPREPLY=( $(compgen -W "--dry-run --confirm --yes --no-reload --json" -- "$cur") ) ;;
                    *) COMPREPLY=( $(compgen -W "--config -c --json" -- "$cur") ) ;;
                esac
            fi
            ;;
        install|installer|setup)
            COMPREPLY=( $(compgen -W "--dry-run --check --non-interactive --yes -y --modules --skip-pkgs --install-pkgs --skip-link --skip-refresh --no-backup --no-snapshot --no-reload --no-completions --theme --scheme --plugins --enable-plugins --hooks --with-greeter --detect-apps --no-detect-apps --force --json --help -h" -- "$cur") )
            ;;
        completions|completion)
            COMPREPLY=( $(compgen -W "zsh bash fish --json" -- "$cur") )
            ;;
    esac
}}

complete -o default -F _nimbo_completions nimbo
"#
    )
}

fn sanitize_fish_desc(raw: &str) -> String {
    raw.replace(['\n', '\r', '\t'], " ")
        .replace('\\', "\\\\")
        .replace('\'', "\\'")
}

fn render_fish() -> String {
    let mut out = String::from("# Completado Fish para nimbo\n\n");
    out.push_str("for __nimbo_cmd in nimbo\n");
    out.push_str("    complete -c $__nimbo_cmd -e\n");
    out.push_str("    complete -c $__nimbo_cmd -f\n");
    out.push_str("    complete -c $__nimbo_cmd -l json -d 'Salida JSON RFC 8259'\n");
    out.push_str("    complete -c $__nimbo_cmd -s h -l help -d 'Muestra ayuda del comando'\n\n");

    for (cmd, desc) in TOP_COMMANDS {
        out.push_str(&format!(
            "    complete -c $__nimbo_cmd -n '__fish_use_subcommand' -a '{cmd}' -d '{}'\n",
            sanitize_fish_desc(desc)
        ));
    }
    out.push('\n');

    // doctor
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from doctor status' -l fix -d 'Repara incidencias seguras detectadas'\n");
    // pkgs
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from pkgs' -a 'check' -d 'Verifica estado de instalación'\n");
    for m in PKGS_MODULES {
        out.push_str(&format!(
            "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from pkgs' -a '{m}'\n"
        ));
    }
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from pkgs' -s m -l module -r -a 'core shell_ui theming cli_suite optional_cli'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from pkgs' -l raw -d 'Emite nombres de paquetes deduplicados'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from pkgs' -l check -d 'Verifica paquetes instalados'\n");

    // link / unlink
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from link unlink' -l dry-run -d 'Simula cambios sin tocar archivos'\n");
    for m in LINK_MODULES {
        out.push_str(&format!(
            "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from link unlink' -a '{m}'\n"
        ));
    }

    // config
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from config cfg; and not __fish_seen_subcommand_from list get set reset refresh sync-apps' -a 'list get set reset refresh sync-apps'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from config cfg' -l explain -d 'Muestra procedencia en las 3 capas'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from config cfg' -l no-reload -d 'Omite reloadConfig por IPC'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from config cfg' -l no-hooks -d 'Omite disparar hooks theme-set'\n");
    let schema_key_list = NIMBO_SCHEMA
        .iter()
        .map(|e| e.scoped_id())
        .collect::<Vec<_>>()
        .join(" ");
    for entry in NIMBO_SCHEMA {
        let id = entry.scoped_id();
        out.push_str(&format!(
            "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from config cfg; and __fish_seen_subcommand_from get set reset; and not __fish_seen_subcommand_from {schema_key_list}' -a '{id}' -d '{}'\n",
            sanitize_fish_desc(entry.description)
        ));
        match entry.kind {
            SchemaKind::Bool => {
                out.push_str(&format!(
                    "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from config cfg; and __fish_seen_subcommand_from set; and __fish_seen_subcommand_from {id}' -a 'true false'\n"
                ));
            }
            SchemaKind::Enum(vals) => {
                let joined = vals.join(" ");
                out.push_str(&format!(
                    "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from config cfg; and __fish_seen_subcommand_from set; and __fish_seen_subcommand_from {id}' -a '{joined}'\n"
                ));
            }
            _ => {}
        }
    }

    // theme
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from theme nimbo; and not __fish_seen_subcommand_from status scheme light dark toggle accent position bubble sync-apps' -a 'status scheme light dark toggle accent position bubble sync-apps'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from theme nimbo; and __fish_seen_subcommand_from scheme' -a 'list dynamic custom'\n");
    for s in CURATED_SCHEMES {
        out.push_str(&format!(
            "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from theme nimbo; and __fish_seen_subcommand_from scheme' -a '{}' -d '{}'\n",
            s.id,
            sanitize_fish_desc(&format!("{} ({})", s.label, s.subtitle))
        ));
    }
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from theme nimbo; and __fish_seen_subcommand_from position' -a 'bottom top left right'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from theme nimbo; and __fish_seen_subcommand_from bubble' -a 'on off'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from theme nimbo' -l explain -d 'Muestra procedencia en las 3 capas'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from theme nimbo' -l no-reload -d 'Omite reloadConfig por IPC'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from theme nimbo' -l no-hooks -d 'Omite disparar hooks theme-set'\n");

    // wallpaper
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from wallpaper wall; and not __fish_seen_subcommand_from catalog list status apply restore control palette stop enforce-thermal' -a 'catalog list status apply restore control palette stop enforce-thermal'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from wallpaper wall; and __fish_seen_subcommand_from control' -a 'pause resume mute unmute rescan fps'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from wallpaper wall; and __fish_seen_subcommand_from apply palette' -F\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from wallpaper wall' -l no-reload\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from wallpaper wall' -l no-hooks\n");

    // gpu & picker
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from gpu' -a 'status drm-env'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from picker' -a 'clipboard emojis'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from picker' -s n -l limit -r\n");

    // sound-fx
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from sound-fx sfx; and not __fish_seen_subcommand_from play list ensure' -a 'play list ensure'\n");
    out.push_str(&format!(
        "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from sound-fx sfx; and __fish_seen_subcommand_from play' -a '{}'\n",
        SOUND_PRESETS.join(" ")
    ));
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from sound-fx sfx' -s v -l volume -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from sound-fx sfx' -l custom -r -F\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from sound-fx sfx' -l critical\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from sound-fx sfx' -l sync\n");

    // biometric
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from biometric bio; and not __fish_seen_subcommand_from status enable disable enroll' -a 'status enable disable enroll'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from biometric bio; and __fish_seen_subcommand_from enable disable enroll' -a 'fprint howdy'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from biometric bio' -l dry-run\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from biometric bio' -l keep-pkg\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from biometric bio' -l no-reload\n");

    // caps, spectrum, plugins, monitor, greeter, completions
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from caps' -l refresh\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from spectrum audio-spectrum' -l bins -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from spectrum audio-spectrum' -l fps -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from spectrum audio-spectrum' -l frames -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from spectrum audio-spectrum' -l raw\n");

    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin; and not __fish_seen_subcommand_from list catalog install init enable disable validate' -a 'list catalog install init enable disable validate'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin; and __fish_seen_subcommand_from install init' -a 'pomodoro world-clock countdown habits'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin' -l id -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin' -s t -l template -r -a 'pomodoro world-clock countdown habits'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin' -l bar\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin' -l enable\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin' -l force\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin' -l dry-run\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin' -l strict\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin' -l no-qmllint\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from plugins plugin' -l no-reload\n");

    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from hooks hook; and not __fish_seen_subcommand_from status list init run test' -a 'status list init run test'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from hooks hook; and __fish_seen_subcommand_from init' -a 'theme-set wallpaper-set post-update all'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from hooks hook; and __fish_seen_subcommand_from status list run test' -a 'theme-set wallpaper-set post-update'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from hooks hook' -l drop-in -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from hooks hook' -l timeout-ms -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from hooks hook' -l event -r -a 'theme-set wallpaper-set post-update'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from hooks hook' -l force\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from hooks hook' -l dry-run\n");

    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon; and not __fish_seen_subcommand_from snapshot stream signal optimize help' -a 'snapshot stream signal optimize help'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon' -s n -l limit -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon' -l sort -r -a 'cpu rss pid name'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon' -l interval-ms -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon' -l pid -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon' -l sig -r -a 'TERM KILL INT STOP CONT'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon' -l action -r -a 'analyze eco restore power-profile'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon' -l nice -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon' -l profile -r -a 'power-saver balanced performance'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from monitor sysmon' -l value -r -a 'power-saver balanced performance'\n");

    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from greeter sddm' -a 'status sync preview install uninstall'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from greeter sddm' -l dry-run\n");

    // update, refresh-config, snapshot
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l dry-run -d 'Simula actualización sin modificar el sistema'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l check\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l no-pull\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l no-build\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l no-link\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l no-refresh\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l no-snapshot\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l no-reload\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l no-hooks\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l allow-dirty\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l remote -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from update upgrade' -l branch -r\n");

    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from refresh-config refresh' -l dry-run\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from refresh-config refresh' -l check\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from refresh-config refresh' -l no-backup\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from refresh-config refresh' -l no-reload\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from refresh-config refresh' -l sync-apps\n");

    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots; and not __fish_seen_subcommand_from status list create diff rollback backups' -a 'status list create diff rollback backups'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots; and __fish_seen_subcommand_from backups' -a 'list restore'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -s c -l config -r -a 'root home'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -s d -l description -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l type -r -a 'single pre post'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l pre -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l cleanup -r -a 'number timeline empty-pre-post none'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l mode -r -a 'auto undochange native'\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -s n -l limit -r\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l nimbo-only\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l important\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l dry-run\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l confirm\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l yes\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from snapshot snap snapshots' -l no-reload\n");

    let install_schemes_fish = CURATED_SCHEMES
        .iter()
        .map(|s| s.id)
        .collect::<Vec<_>>()
        .join(" ");
    let install_mods_fish = PKGS_MODULES.join(" ");
    let install_plugins_fish = PLUGIN_TEMPLATES.join(" ");
    let install_hooks_fish = HOOK_EVENTS.join(" ");
    for flag in [
        "dry-run",
        "check",
        "non-interactive",
        "skip-pkgs",
        "install-pkgs",
        "skip-link",
        "skip-refresh",
        "no-backup",
        "no-snapshot",
        "no-reload",
        "no-completions",
        "enable-plugins",
        "with-greeter",
        "detect-apps",
        "no-detect-apps",
        "force",
    ] {
        out.push_str(&format!(
            "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from install installer setup' -l {flag}\n"
        ));
    }
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from install installer setup' -s y -l yes\n");
    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from install installer setup' -l theme -r -a 'dark light'\n");
    out.push_str(&format!(
        "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from install installer setup' -l scheme -r -a 'dynamic custom {install_schemes_fish}'\n"
    ));
    out.push_str(&format!(
        "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from install installer setup' -l modules -r -a '{install_mods_fish}'\n"
    ));
    out.push_str(&format!(
        "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from install installer setup' -l plugins -r -a '{install_plugins_fish}'\n"
    ));
    out.push_str(&format!(
        "    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from install installer setup' -l hooks -r -a '{install_hooks_fish} all'\n"
    ));

    out.push_str("    complete -c $__nimbo_cmd -n '__fish_seen_subcommand_from completions completion' -a 'zsh bash fish'\n");
    out.push_str("end\n");
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_completions_args_valid_and_invalid() {
        assert_eq!(
            parse_completions_args(&["zsh".into()]).unwrap(),
            CompletionShell::Zsh
        );
        assert_eq!(
            parse_completions_args(&["BASH".into()]).unwrap(),
            CompletionShell::Bash
        );
        assert_eq!(
            parse_completions_args(&["fish".into()]).unwrap(),
            CompletionShell::Fish
        );

        assert!(parse_completions_args(&[]).is_err());
        assert!(parse_completions_args(&["pwsh".into()]).is_err());
        assert!(parse_completions_args(&["--unknown".into()]).is_err());
        assert!(parse_completions_args(&["zsh".into(), "extra".into()]).is_err());
    }

    #[test]
    fn test_zsh_completion_contains_schema_keys_and_schemes() {
        let zsh = render_completion(CompletionShell::Zsh);
        assert!(zsh.starts_with("#compdef nimbo\n"));
        assert!(zsh.contains("_nimbo()"));
        assert!(zsh.contains("appearance.theme:"));
        assert!(zsh.contains("greeter:"));
        assert!(zsh.contains("update:"));
        assert!(zsh.contains("refresh-config:"));
        assert!(zsh.contains("snapshot:"));
        assert!(zsh.contains("hooks:"));
        assert!(zsh.contains("world-clock"));
        assert!(zsh.contains("theme-set"));
        assert!(zsh.contains("install:"));
        assert!(zsh.contains("--with-greeter"));
        assert!(zsh.contains("--detect-apps"));
        assert!(zsh.contains("completions:"));
        for scheme in CURATED_SCHEMES {
            assert!(
                zsh.contains(&format!("{}:", scheme.id)),
                "Falta esquema {} en zsh completions",
                scheme.id
            );
        }
        assert!(zsh.contains("compdef _nimbo nimbo\n"));
    }

    #[test]
    fn test_bash_completion_registers_nimbo_binary() {
        let bash = render_completion(CompletionShell::Bash);
        assert!(bash.contains("complete -o default -F _nimbo_completions nimbo\n"));
        assert!(bash.contains("appearance.theme"));
        assert!(bash.contains("nimbo-tinta"));
        assert!(bash.contains("world-clock"));
        assert!(bash.contains("theme-set"));
        assert!(bash.contains("--with-greeter"));
        assert!(bash.contains("--detect-apps"));
        for (cmd, _) in TOP_COMMANDS {
            assert!(
                bash.contains(cmd),
                "Falta comando '{cmd}' en bash completions"
            );
        }
    }

    #[test]
    fn test_fish_completion_covers_all_top_commands() {
        let fish = render_completion(CompletionShell::Fish);
        assert!(fish.contains("for __nimbo_cmd in nimbo\n"));
        for (cmd, _) in TOP_COMMANDS {
            assert!(
                fish.contains(&format!("-a '{cmd}'")),
                "Falta comando '{cmd}' en fish completions"
            );
        }
        assert!(fish.contains("appearance.theme"));
        assert!(fish.contains("nimbo-tinta"));
        assert!(fish.contains("-l with-greeter"));
        assert!(fish.contains("-l detect-apps"));
    }
}
