use std::collections::BTreeSet;
use std::env;
use std::fs;
use std::io::Write;
use std::path::{Component, Path, PathBuf};
use std::process::Command;

use crate::codec::{JsonValue, json_escape, parse_json};
use crate::linker::expand_home;
use crate::system::which_exists;
use crate::theme;

pub const DEFAULT_WIDTH: u32 = 320;
pub const MIN_WIDTH: u32 = 160;
pub const MAX_WIDTH: u32 = 640;

pub const DEFAULT_HEIGHT: u32 = 176;
pub const MIN_HEIGHT: u32 = 80;
pub const MAX_HEIGHT: u32 = 520;

/// Catálogo exacto de iconos vectoriales soportados por `dots/quickshell/NimboIcon.qml`.
pub const NIMBO_ICON_NAMES: &[&str] = &[
    "archivos",
    "terminal",
    "navegador",
    "apps",
    "codigo",
    "musica",
    "ajustes",
    "wifi",
    "volume",
    "volume-0",
    "volume-1",
    "volume-2",
    "volume-3",
    "battery",
    "battery-0",
    "battery-1",
    "battery-2",
    "battery-3",
    "battery-charging",
    "ethernet",
    "rendimiento",
    "search",
    "notas",
    "imagenes",
    "file-text",
    "corner-down-left",
    "arrow-right",
    "user",
    "bluetooth",
    "bluetooth-connected",
    "headphones",
    "refresh",
    "gamepad",
    "mic",
    "mic-off",
    "volume-x",
    "sliders",
    "moon",
    "sun-moon",
    "sun",
    "skip-back",
    "pause",
    "play",
    "globe",
    "skip-forward",
    "activity",
    "lock",
    "unlock",
    "log-out",
    "chat",
    "power",
    "chevron-right",
    "chevron-left",
    "calendar",
    "plus",
    "close",
    "clock",
    "cloud",
    "cloud-rain",
    "cloud-lightning",
    "wind",
    "droplet",
    "chevron-down",
    "check",
    "panel-bottom",
    "panel-right",
    "palette",
    "monitor",
    "keyboard",
    "shield",
    "shield-check",
    "info",
    "cpu",
    "gpu",
    "memory",
    "storage",
    "network",
    "thermometer",
    "arrow-down",
    "arrow-up",
    "bell",
    "bell-off",
    "trash",
    "image",
    "star",
    "sparkles",
    "eye",
    "eye-off",
    "filter",
    "tag",
    "camera",
    "video",
    "crop",
    "pen",
    "arrow-up-right",
    "square",
    "circle",
    "type",
    "highlighter",
    "pixelate",
    "undo",
    "copy",
    "download",
    "qr-code",
    "scan-text",
    "maximize",
    "minimize",
    "external-link",
    "crosshair",
    "clipboard",
    "smile",
    "link",
    "pin",
    "sliders-h",
    "layers",
    "speed",
    "zap",
    "fondos",
    "grid",
    "fingerprint",
    "scan-face",
];

const NIMBO_THEME_TOKENS: &[&str] = &[
    "theme.surfaceBase",
    "theme.surfaceBar",
    "theme.surfaceCard",
    "theme.surfaceElevated",
    "theme.surfaceMuted",
    "theme.accent",
    "theme.accentColor",
    "theme.accentHover",
    "theme.accentLight",
    "theme.accentDim",
    "theme.accentSoft",
    "theme.onAccentSecondary",
    "theme.canvasDeep",
    "theme.borderSubtle",
    "theme.textPrimary",
    "theme.textSecondary",
    "theme.textMuted",
    "theme.pureWhite",
    "theme.statusGreen",
    "theme.statusDanger",
    "theme.fontBrand",
    "theme.fontUI",
    "theme.fontMono",
];

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct CatalogPluginSpec {
    pub id: &'static str,
    pub name: &'static str,
    pub description: &'static str,
    pub icon: &'static str,
    pub plugin_type: &'static str,
    pub width: u32,
    pub height: u32,
    pub has_bar: bool,
}

impl CatalogPluginSpec {
    pub fn to_json(self) -> String {
        format!(
            "{{\"id\":\"{}\",\"name\":\"{}\",\"description\":\"{}\",\"icon\":\"{}\",\"type\":\"{}\",\"width\":{},\"height\":{},\"has_bar\":{},\"contract_native\":true}}",
            json_escape(self.id),
            json_escape(self.name),
            json_escape(self.description),
            json_escape(self.icon),
            json_escape(self.plugin_type),
            self.width,
            self.height,
            self.has_bar,
        )
    }
}

pub const PLUGIN_CATALOG: &[CatalogPluginSpec] = &[
    CatalogPluginSpec {
        id: "pomodoro",
        name: "Pomodoro",
        description: "Temporizador de enfoque 25/5/15m sincronizado con Marea Viva",
        icon: "clock",
        plugin_type: "both",
        width: 320,
        height: 176,
        has_bar: true,
    },
    CatalogPluginSpec {
        id: "world-clock",
        name: "Reloj Mundial",
        description: "Husos horarios internacionales en vivo con icono solar/lunar",
        icon: "globe",
        plugin_type: "both",
        width: 320,
        height: 176,
        has_bar: true,
    },
    CatalogPluginSpec {
        id: "countdown",
        name: "Cuenta Regresiva",
        description: "Temporizador rápido con presets 1/5/10/15/30m y BarPill en vivo",
        icon: "zap",
        plugin_type: "both",
        width: 320,
        height: 176,
        has_bar: true,
    },
    CatalogPluginSpec {
        id: "habits",
        name: "Hábitos Diarios",
        description: "Checklist interactivo 0-CPU para hidratación, pausas y enfoque",
        icon: "check",
        plugin_type: "widget",
        width: 320,
        height: 196,
        has_bar: false,
    },
];

pub fn find_catalog_plugin(id: &str) -> Option<&'static CatalogPluginSpec> {
    let norm = id.trim().to_ascii_lowercase();
    PLUGIN_CATALOG.iter().find(|p| p.id == norm)
}

pub fn is_valid_nimbo_icon(name: &str) -> bool {
    NIMBO_ICON_NAMES.contains(&name.trim())
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ContractIssue {
    pub rule: &'static str,
    pub severity: &'static str, // "error" | "warning"
    pub file: String,
    pub line: usize,
    pub message: String,
}

impl ContractIssue {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"rule\":\"{}\",\"severity\":\"{}\",\"file\":\"{}\",\"line\":{},\"message\":\"{}\"}}",
            json_escape(self.rule),
            json_escape(self.severity),
            json_escape(&self.file),
            self.line,
            json_escape(&self.message),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginValidationReport {
    pub ok: bool,
    pub id: String,
    pub plugin_dir: PathBuf,
    pub files_checked: Vec<PathBuf>,
    pub errors: Vec<ContractIssue>,
    pub warnings: Vec<ContractIssue>,
    pub qmllint_checked: bool,
    pub summary: String,
}

impl PluginValidationReport {
    pub fn to_json(&self) -> String {
        let files_json = format_path_array(&self.files_checked);
        let errs_json = self
            .errors
            .iter()
            .map(ContractIssue::to_json)
            .collect::<Vec<_>>()
            .join(",");
        let warns_json = self
            .warnings
            .iter()
            .map(ContractIssue::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"ok\":{},\"id\":\"{}\",\"plugin_dir\":\"{}\",\"files_checked\":{},\"errors\":[{}],\"warnings\":[{}],\"error_count\":{},\"warning_count\":{},\"qmllint_checked\":{},\"summary\":\"{}\"}}",
            self.ok,
            json_escape(&self.id),
            json_escape(&self.plugin_dir.to_string_lossy()),
            files_json,
            errs_json,
            warns_json,
            self.errors.len(),
            self.warnings.len(),
            self.qmllint_checked,
            json_escape(&self.summary),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginDescriptor {
    pub id: String,
    pub name: String,
    pub version: String,
    pub description: String,
    pub icon: String,
    pub plugin_type: String,
    pub plugin_dir: String,
    pub entry_path: String,
    pub bar_entry_path: String,
    pub width: u32,
    pub height: u32,
    pub enabled: bool,
    pub contract_ok: bool,
    pub contract_errors: usize,
    pub contract_warnings: usize,
    pub contract_summary: String,
}

impl PluginDescriptor {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"id\":\"{}\",\"name\":\"{}\",\"version\":\"{}\",\"description\":\"{}\",\"icon\":\"{}\",\"type\":\"{}\",\"plugin_dir\":\"{}\",\"entry_path\":\"{}\",\"bar_entry_path\":\"{}\",\"width\":{},\"height\":{},\"enabled\":{},\"contract_ok\":{},\"contract_errors\":{},\"contract_warnings\":{},\"contract_summary\":\"{}\"}}",
            json_escape(&self.id),
            json_escape(&self.name),
            json_escape(&self.version),
            json_escape(&self.description),
            json_escape(&self.icon),
            json_escape(&self.plugin_type),
            json_escape(&self.plugin_dir),
            json_escape(&self.entry_path),
            json_escape(&self.bar_entry_path),
            self.width,
            self.height,
            self.enabled,
            self.contract_ok,
            self.contract_errors,
            self.contract_warnings,
            json_escape(&self.contract_summary),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginListReport {
    pub plugins_dir: PathBuf,
    pub plugins: Vec<PluginDescriptor>,
}

impl PluginListReport {
    pub fn to_json(&self) -> String {
        let items = self
            .plugins
            .iter()
            .map(PluginDescriptor::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"plugins_dir\":\"{}\",\"plugins\":[{}]}}",
            json_escape(&self.plugins_dir.to_string_lossy()),
            items
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginInitOutcome {
    pub id: String,
    pub template: String,
    pub plugin_type: String,
    pub plugin_dir: PathBuf,
    pub dry_run: bool,
    pub created: Vec<PathBuf>,
    pub preserved: Vec<PathBuf>,
    pub validation: PluginValidationReport,
}

impl PluginInitOutcome {
    pub fn to_json(&self) -> String {
        let created_json = format_path_array(&self.created);
        let preserved_json = format_path_array(&self.preserved);
        format!(
            "{{\"ok\":true,\"id\":\"{}\",\"template\":\"{}\",\"type\":\"{}\",\"plugin_dir\":\"{}\",\"dry_run\":{},\"created\":{},\"preserved\":{},\"validation\":{}}}",
            json_escape(&self.id),
            json_escape(&self.template),
            json_escape(&self.plugin_type),
            json_escape(&self.plugin_dir.to_string_lossy()),
            self.dry_run,
            created_json,
            preserved_json,
            self.validation.to_json(),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginInstallOutcome {
    pub id: String,
    pub source: String,
    pub source_kind: &'static str, // "catalog" | "local"
    pub plugin_type: String,
    pub plugin_dir: PathBuf,
    pub dry_run: bool,
    pub enabled: bool,
    pub created: Vec<PathBuf>,
    pub preserved: Vec<PathBuf>,
    pub validation: PluginValidationReport,
}

impl PluginInstallOutcome {
    pub fn to_json(&self) -> String {
        let created_json = format_path_array(&self.created);
        let preserved_json = format_path_array(&self.preserved);
        format!(
            "{{\"ok\":true,\"id\":\"{}\",\"source\":\"{}\",\"source_kind\":\"{}\",\"type\":\"{}\",\"plugin_dir\":\"{}\",\"dry_run\":{},\"enabled\":{},\"created\":{},\"preserved\":{},\"validation\":{}}}",
            json_escape(&self.id),
            json_escape(&self.source),
            json_escape(self.source_kind),
            json_escape(&self.plugin_type),
            json_escape(&self.plugin_dir.to_string_lossy()),
            self.dry_run,
            self.enabled,
            created_json,
            preserved_json,
            self.validation.to_json(),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginToggleOutcome {
    pub ok: bool,
    pub id: String,
    pub enabled: bool,
    pub enabled_plugins: Vec<String>,
    pub reloaded: bool,
    pub validation: Option<PluginValidationReport>,
}

impl PluginToggleOutcome {
    pub fn to_json(&self) -> String {
        let arr = self
            .enabled_plugins
            .iter()
            .map(|s| format!("\"{}\"", json_escape(s)))
            .collect::<Vec<_>>()
            .join(",");
        let val_json = self
            .validation
            .as_ref()
            .map(PluginValidationReport::to_json)
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"ok\":{},\"id\":\"{}\",\"enabled\":{},\"enabled_plugins\":[{}],\"reloaded\":{},\"validation\":{}}}",
            self.ok,
            json_escape(&self.id),
            self.enabled,
            arr,
            self.reloaded,
            val_json,
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PluginsCliArgs {
    pub sub: String,
    pub target: Option<String>,
    pub id: Option<String>,
    pub template: Option<String>,
    pub bar: bool,
    pub enable: bool,
    pub force: bool,
    pub dry_run: bool,
    pub strict: bool,
    pub no_qmllint: bool,
    pub no_reload: bool,
}

pub fn parse_plugins_args(sub_args: &[String]) -> Result<PluginsCliArgs, String> {
    let mut bar = false;
    let mut enable = false;
    let mut force = false;
    let mut dry_run = false;
    let mut strict = false;
    let mut no_qmllint = false;
    let mut no_reload = false;
    let mut id_flag: Option<String> = None;
    let mut template_flag: Option<String> = None;
    let mut pos: Vec<&str> = Vec::new();

    let mut i = 0usize;
    while i < sub_args.len() {
        let arg = sub_args[i].as_str();
        match arg {
            "--bar" => {
                bar = true;
                i += 1;
            }
            "--enable" => {
                enable = true;
                i += 1;
            }
            "--force" => {
                force = true;
                i += 1;
            }
            "--dry-run" | "--check" => {
                dry_run = true;
                i += 1;
            }
            "--strict" => {
                strict = true;
                i += 1;
            }
            "--no-qmllint" => {
                no_qmllint = true;
                i += 1;
            }
            "--no-reload" => {
                no_reload = true;
                i += 1;
            }
            "--id" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba un ID tras '--id'".to_string());
                };
                id_flag = Some(v.clone());
                i += 2;
            }
            "--template" | "-t" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err(format!("Se esperaba una plantilla tras '{arg}'"));
                };
                template_flag = Some(v.clone());
                i += 2;
            }
            "--help" | "-h" | "help" => {
                pos.push("help");
                i += 1;
            }
            other => {
                if let Some(v) = other.strip_prefix("--id=") {
                    id_flag = Some(v.to_string());
                    i += 1;
                } else if let Some(v) = other.strip_prefix("--template=") {
                    template_flag = Some(v.to_string());
                    i += 1;
                } else if other.starts_with('-') {
                    return Err(format!("Opción desconocida para plugins: '{other}'"));
                } else {
                    pos.push(other);
                    i += 1;
                }
            }
        }
    }

    let sub = pos.first().copied().unwrap_or("list").to_string();
    let target = pos.get(1).map(|s| (*s).to_string());
    let effective_id = id_flag.or_else(|| {
        if sub == "init" {
            target.clone()
        } else {
            None
        }
    });

    Ok(PluginsCliArgs {
        sub,
        target,
        id: effective_id,
        template: template_flag,
        bar,
        enable,
        force,
        dry_run,
        strict,
        no_qmllint,
        no_reload,
    })
}

pub fn default_plugins_dir() -> PathBuf {
    if let Ok(xdg) = env::var("XDG_CONFIG_HOME")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg).join("nimbo/plugins");
    }
    expand_home("~/.config/nimbo/plugins")
}

/// Valida estrictamente el patrón `^[a-z0-9][a-z0-9_-]{0,39}$`.
pub fn is_valid_plugin_id(id: &str) -> bool {
    let bytes = id.as_bytes();
    if bytes.is_empty() || bytes.len() > 40 {
        return false;
    }
    let first = bytes[0];
    if !(first.is_ascii_lowercase() || first.is_ascii_digit()) {
        return false;
    }
    bytes[1..]
        .iter()
        .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || *b == b'_' || *b == b'-')
}

fn read_enabled_plugin_set(repo_root: &Path) -> Vec<String> {
    let Ok((_, resolved)) = theme::get_schema_key(repo_root, "widgets.enabled_plugins") else {
        return Vec::new();
    };
    parse_enabled_plugins_csv(&resolved.value)
}

pub fn parse_enabled_plugins_csv(raw: &str) -> Vec<String> {
    let mut out = Vec::new();
    let mut seen = BTreeSet::new();
    for seg in raw.split(',') {
        let id = seg.trim().to_ascii_lowercase();
        if is_valid_plugin_id(&id) && seen.insert(id.clone()) {
            out.push(id);
        }
    }
    out
}

#[cfg(test)]
pub fn scan_plugins(plugins_dir: &Path) -> PluginListReport {
    scan_plugins_with_enabled(plugins_dir, &[])
}

pub fn scan_plugins_with_enabled(plugins_dir: &Path, enabled_ids: &[String]) -> PluginListReport {
    let mut plugins = Vec::new();
    let Ok(entries) = fs::read_dir(plugins_dir) else {
        return PluginListReport {
            plugins_dir: plugins_dir.to_path_buf(),
            plugins,
        };
    };

    for entry in entries.flatten() {
        let path = entry.path();
        if let Some(mut desc) = load_plugin_from_dir(&path) {
            desc.enabled = enabled_ids.iter().any(|id| id == &desc.id);
            plugins.push(desc);
        }
    }

    plugins.sort_by(|a, b| a.id.cmp(&b.id).then_with(|| a.plugin_dir.cmp(&b.plugin_dir)));

    PluginListReport {
        plugins_dir: plugins_dir.to_path_buf(),
        plugins,
    }
}

pub fn load_plugin_from_dir(plugin_dir: &Path) -> Option<PluginDescriptor> {
    let dir_name = plugin_dir.file_name()?.to_str()?;
    if !is_valid_plugin_id(dir_name) || !plugin_dir.is_dir() {
        return None;
    }

    let canon_dir = fs::canonicalize(plugin_dir).ok()?;
    let manifest_path = plugin_dir.join("manifest.json");
    let canon_manifest = fs::canonicalize(&manifest_path).ok()?;
    if !canon_manifest.starts_with(&canon_dir) || !canon_manifest.is_file() {
        return None;
    }

    let raw = fs::read_to_string(&canon_manifest).ok()?;
    let val = parse_json(&raw).ok()?;
    let obj = val.as_object()?;

    let id = match obj.get("id") {
        Some(v) => {
            let s = v.as_str()?;
            if !is_valid_plugin_id(s) {
                return None;
            }
            s.to_string()
        }
        None => dir_name.to_string(),
    };

    let name = obj
        .get("name")
        .and_then(JsonValue::as_str)
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or(&id)
        .to_string();

    let version = obj
        .get("version")
        .and_then(JsonValue::as_str)
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("0.1.0")
        .to_string();

    let description = obj
        .get("description")
        .and_then(JsonValue::as_str)
        .unwrap_or("")
        .to_string();

    let icon = obj
        .get("icon")
        .and_then(JsonValue::as_str)
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("sparkles")
        .to_string();

    let plugin_type = match obj
        .get("type")
        .and_then(JsonValue::as_str)
        .map(str::trim)
        .map(str::to_ascii_lowercase)
        .as_deref()
    {
        Some("bar") => "bar",
        Some("both") => "both",
        _ => "widget",
    }
    .to_string();

    let entry_rel = obj
        .get("entry")
        .and_then(JsonValue::as_str)
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("Widget.qml");

    let bar_entry_rel = obj
        .get("barEntry")
        .and_then(JsonValue::as_str)
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("BarPill.qml");

    let needs_widget = plugin_type == "widget" || plugin_type == "both";
    let needs_bar = plugin_type == "bar" || plugin_type == "both";

    let entry_path = if needs_widget {
        resolve_safe_qml_entry(plugin_dir, &canon_dir, entry_rel)?
            .to_string_lossy()
            .into_owned()
    } else {
        String::new()
    };

    let bar_entry_path = if needs_bar {
        resolve_safe_qml_entry(plugin_dir, &canon_dir, bar_entry_rel)?
            .to_string_lossy()
            .into_owned()
    } else {
        String::new()
    };

    let width = obj
        .get("width")
        .and_then(JsonValue::as_f64)
        .filter(|n| n.is_finite())
        .map(|n| n.clamp(MIN_WIDTH as f64, MAX_WIDTH as f64).round() as u32)
        .unwrap_or(DEFAULT_WIDTH);

    let height = obj
        .get("height")
        .and_then(JsonValue::as_f64)
        .filter(|n| n.is_finite())
        .map(|n| n.clamp(MIN_HEIGHT as f64, MAX_HEIGHT as f64).round() as u32)
        .unwrap_or(DEFAULT_HEIGHT);

    let contract = validate_plugin_dir(plugin_dir, false);

    Some(PluginDescriptor {
        id,
        name,
        version,
        description,
        icon,
        plugin_type,
        plugin_dir: canon_dir.to_string_lossy().into_owned(),
        entry_path,
        bar_entry_path,
        width,
        height,
        enabled: false,
        contract_ok: contract.errors.is_empty(),
        contract_errors: contract.errors.len(),
        contract_warnings: contract.warnings.len(),
        contract_summary: contract.summary,
    })
}

fn resolve_safe_qml_entry(
    plugin_dir: &Path,
    canon_dir: &Path,
    rel_path: &str,
) -> Option<PathBuf> {
    let trimmed = rel_path.trim();
    if trimmed.is_empty()
        || trimmed.contains('\0')
        || trimmed.contains('\\')
        || trimmed.starts_with('/')
        || !trimmed.ends_with(".qml")
    {
        return None;
    }

    let rel = Path::new(trimmed);
    if rel.is_absolute() {
        return None;
    }

    let mut has_normal = false;
    for comp in rel.components() {
        match comp {
            Component::Normal(_) => has_normal = true,
            Component::CurDir => {}
            Component::ParentDir | Component::RootDir | Component::Prefix(_) => return None,
        }
    }
    if !has_normal {
        return None;
    }

    let candidate = plugin_dir.join(rel);
    let canon_file = fs::canonicalize(&candidate).ok()?;
    if !canon_file.starts_with(canon_dir) || !canon_file.is_file() {
        return None;
    }
    Some(canon_file)
}

fn collect_plugin_qml_files(dir: &Path, canon_dir: &Path, out: &mut Vec<PathBuf>, errors: &mut Vec<ContractIssue>) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    let mut paths: Vec<PathBuf> = entries.flatten().map(|e| e.path()).collect();
    paths.sort();

    for path in paths {
        let Ok(sym_meta) = fs::symlink_metadata(&path) else {
            continue;
        };
        if sym_meta.file_type().is_symlink() {
            match fs::canonicalize(&path) {
                Ok(c) if c.starts_with(canon_dir) => {
                    if c.is_dir() {
                        collect_plugin_qml_files(&c, canon_dir, out, errors);
                    } else if path.extension().and_then(|s| s.to_str()) == Some("qml") {
                        out.push(c);
                    }
                }
                _ => {
                    errors.push(ContractIssue {
                        rule: "safe-containment",
                        severity: "error",
                        file: path.file_name().and_then(|s| s.to_str()).unwrap_or("?").to_string(),
                        line: 1,
                        message: "Symlink saliente o roto dentro del directorio del plugin".to_string(),
                    });
                }
            }
            continue;
        }
        if sym_meta.is_dir() {
            collect_plugin_qml_files(&path, canon_dir, out, errors);
        } else if sym_meta.is_file() && path.extension().and_then(|s| s.to_str()) == Some("qml") {
            out.push(path);
        }
    }
}

/// Elimina comentarios `//` y `/* ... */` respetando cadenas `"..."`, `'...'` y `` `...` ``
/// y preservando exactamente los saltos de línea para mantener números de línea 1:1.
pub fn strip_qml_comments_preserving_lines(src: &str) -> String {
    let bytes = src.as_bytes();
    let len = bytes.len();
    let mut out = String::with_capacity(len);
    let mut i = 0usize;
    let mut in_quote: Option<u8> = None;

    while i < len {
        let b = bytes[i];
        if let Some(q) = in_quote {
            let ch = src[i..].chars().next().unwrap_or('\0');
            out.push(ch);
            if b == b'\\' && i + 1 < len {
                i += ch.len_utf8();
                let next_ch = src[i..].chars().next().unwrap_or('\0');
                out.push(next_ch);
                i += next_ch.len_utf8();
                continue;
            }
            if b == q {
                in_quote = None;
            }
            i += ch.len_utf8();
            continue;
        }

        if b == b'"' || b == b'\'' || b == b'`' {
            in_quote = Some(b);
            out.push(b as char);
            i += 1;
            continue;
        }

        if b == b'/' && i + 1 < len && bytes[i + 1] == b'/' {
            i += 2;
            while i < len && bytes[i] != b'\n' {
                i += 1;
            }
            continue;
        }

        if b == b'/' && i + 1 < len && bytes[i + 1] == b'*' {
            i += 2;
            while i + 1 < len && !(bytes[i] == b'*' && bytes[i + 1] == b'/') {
                if bytes[i] == b'\n' {
                    out.push('\n');
                }
                i += 1;
            }
            if i + 1 < len {
                i += 2;
            } else {
                i = len;
            }
            continue;
        }

        let ch = src[i..].chars().next().unwrap_or('\0');
        out.push(ch);
        i += ch.len_utf8();
    }

    out
}

fn contains_unicode_emoji(text: &str) -> Option<char> {
    for ch in text.chars() {
        let cp = ch as u32;
        if (0x1F300..=0x1FAFF).contains(&cp) || (0x2600..=0x27BF).contains(&cp) {
            return Some(ch);
        }
    }
    None
}

fn find_line_hex_literal(line: &str) -> Option<&str> {
    let bytes = line.as_bytes();
    let mut i = 0usize;
    while i < bytes.len() {
        if bytes[i] == b'#' {
            let mut j = i + 1;
            while j < bytes.len() && bytes[j].is_ascii_hexdigit() {
                j += 1;
            }
            let hex_len = j - (i + 1);
            let boundary_ok =
                j == bytes.len() || (!bytes[j].is_ascii_alphanumeric() && bytes[j] != b'_');
            if (3..=8).contains(&hex_len) && boundary_ok {
                return Some(&line[i..j]);
            }
        }
        i += 1;
    }
    None
}

fn is_numeric_literal_arg(raw: &str) -> bool {
    let t = raw.trim();
    if t.is_empty() {
        return false;
    }
    let s = t.strip_prefix(['+', '-']).unwrap_or(t);
    if s.is_empty() {
        return false;
    }
    let mut saw_digit = false;
    let mut saw_dot = false;
    for b in s.bytes() {
        if b.is_ascii_digit() {
            saw_digit = true;
        } else if b == b'.' && !saw_dot {
            saw_dot = true;
        } else {
            return false;
        }
    }
    saw_digit
}

fn split_top_level_args(args_str: &str) -> Vec<&str> {
    let mut out = Vec::new();
    let mut depth = 0usize;
    let mut start = 0usize;
    let mut in_quote: Option<u8> = None;
    let bytes = args_str.as_bytes();
    let mut i = 0usize;

    while i < bytes.len() {
        let b = bytes[i];
        if let Some(q) = in_quote {
            if b == b'\\' {
                i += 2;
                continue;
            }
            if b == q {
                in_quote = None;
            }
            i += 1;
            continue;
        }
        match b {
            b'"' | b'\'' => in_quote = Some(b),
            b'(' | b'[' | b'{' => depth += 1,
            b')' | b']' | b'}' => depth = depth.saturating_sub(1),
            b',' if depth == 0 => {
                out.push(args_str[start..i].trim());
                start = i + 1;
            }
            _ => {}
        }
        i += 1;
    }
    if start <= args_str.len() {
        out.push(args_str[start..].trim());
    }
    out
}

fn line_number_at_offset(text: &str, byte_idx: usize) -> usize {
    text[..byte_idx.min(text.len())]
        .bytes()
        .filter(|&b| b == b'\n')
        .count()
        + 1
}

fn check_qt_color_calls(stripped: &str, file_label: &str, errors: &mut Vec<ContractIssue>) {
    for needle in ["Qt.rgba(", "Qt.hsla(", "Qt.hsva("] {
        let mut search_from = 0usize;
        while let Some(rel) = stripped[search_from..].find(needle) {
            let call_start = search_from + rel;
            let open_idx = call_start + needle.len() - 1;
            let bytes = stripped.as_bytes();
            let mut depth = 0usize;
            let mut close_idx = None;
            let mut in_quote: Option<u8> = None;
            let mut k = open_idx;

            while k < bytes.len() {
                let b = bytes[k];
                if let Some(q) = in_quote {
                    if b == b'\\' {
                        k += 2;
                        continue;
                    }
                    if b == q {
                        in_quote = None;
                    }
                    k += 1;
                    continue;
                }
                match b {
                    b'"' | b'\'' => in_quote = Some(b),
                    b'(' => depth += 1,
                    b')' => {
                        depth = depth.saturating_sub(1);
                        if depth == 0 {
                            close_idx = Some(k);
                            break;
                        }
                    }
                    _ => {}
                }
                k += 1;
            }

            if let Some(end) = close_idx {
                let args_slice = &stripped[open_idx + 1..end];
                let args = split_top_level_args(args_slice);
                if args.len() >= 3
                    && (is_numeric_literal_arg(args[0])
                        || is_numeric_literal_arg(args[1])
                        || is_numeric_literal_arg(args[2]))
                {
                    errors.push(ContractIssue {
                        rule: "no-hardcoded-rgba",
                        severity: "error",
                        file: file_label.to_string(),
                        line: line_number_at_offset(stripped, call_start),
                        message: format!(
                            "{} usa canales RGB/HSV/HSL numéricos fijos; deriva canales de theme.* (ej. Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.14))",
                            needle.trim_end_matches('(')
                        ),
                    });
                }
                search_from = end + 1;
            } else {
                search_from = open_idx + 1;
            }
        }
    }
}

fn is_color_property_name(prop_path: &str) -> bool {
    let last_seg = prop_path.rsplit('.').next().unwrap_or(prop_path);
    if last_seg == "color" {
        return true;
    }
    last_seg.ends_with("Color")
        && !last_seg.starts_with("is")
        && !last_seg.starts_with("has")
}

fn check_line_properties_and_tokens(
    stripped: &str,
    file_label: &str,
    errors: &mut Vec<ContractIssue>,
    warnings: &mut Vec<ContractIssue>,
) {
    let mut in_timer = false;
    let mut timer_depth = 0usize;

    for (idx, line) in stripped.lines().enumerate() {
        let lineno = idx + 1;
        let trimmed = line.trim();

        if let Some(hex) = find_line_hex_literal(line) {
            errors.push(ContractIssue {
                rule: "no-hex-literal",
                severity: "error",
                file: file_label.to_string(),
                line: lineno,
                message: format!("Literal hexadecimal '{hex}' prohibido; usa tokens theme.*"),
            });
        }

        if let Some(ch) = contains_unicode_emoji(line) {
            errors.push(ContractIssue {
                rule: "no-emoji-glyph",
                severity: "error",
                file: file_label.to_string(),
                line: lineno,
                message: format!("Emoji/pictograma '{ch}' prohibido; usa iconos vectoriales NimboIcon/nimboIconUrl"),
            });
        }

        if line.contains("QtQuick.Controls") {
            errors.push(ContractIssue {
                rule: "no-qtquick-controls",
                severity: "error",
                file: file_label.to_string(),
                line: lineno,
                message: "Import QtQuick.Controls prohibido; usa primitivas QtQuick + tokens NimboTheme".to_string(),
            });
        }

        for es2019 in [".trimStart(", ".trimEnd(", ".replaceAll(", ".flatMap(", "Object.hasOwn("] {
            if line.contains(es2019) {
                errors.push(ContractIssue {
                    rule: "no-es2019-js",
                    severity: "error",
                    file: file_label.to_string(),
                    line: lineno,
                    message: format!("Método JS '{es2019}' incompatible con motor Qt6 V4"),
                });
            }
        }

        for forbidden in ["eval(", "new Function(", "Quickshell.DesktopEntries"] {
            if line.contains(forbidden) {
                errors.push(ContractIssue {
                    rule: "security-forbidden-api",
                    severity: "error",
                    file: file_label.to_string(),
                    line: lineno,
                    message: format!("API prohibida por seguridad/estabilidad: '{forbidden}'"),
                });
            }
        }

        // Verificar propiedades declarativas `prop: valor` fuera de strings
        if let Some((lhs_raw, rhs_raw)) = split_qml_property_assignment(line) {
            let prop_name = lhs_raw.split_whitespace().last().unwrap_or("");
            let rhs = rhs_raw.trim().trim_end_matches(';').trim();

            if prop_name == "font.family" && extract_quoted_literal(rhs).is_some() {
                errors.push(ContractIssue {
                    rule: "no-hardcoded-font-family",
                    severity: "error",
                    file: file_label.to_string(),
                    line: lineno,
                    message: "Fuente literal prohibida en font.family; usa theme.fontUI, theme.fontBrand o theme.fontMono".to_string(),
                });
            }

            if is_color_property_name(prop_name)
                && let Some(col_lit) = extract_quoted_literal(rhs)
                && !col_lit.eq_ignore_ascii_case("transparent")
            {
                errors.push(ContractIssue {
                    rule: "no-named-color-literal",
                    severity: "error",
                    file: file_label.to_string(),
                    line: lineno,
                    message: format!("Color literal \"{col_lit}\" prohibido en '{prop_name}'; usa theme.*"),
                });
            }
        }

        // Seguimiento básico de Timer { running: true }
        if !in_timer && trimmed.starts_with("Timer") && trimmed.contains('{') {
            in_timer = true;
            timer_depth = line.matches('{').count().saturating_sub(line.matches('}').count());
            if timer_depth == 0 {
                in_timer = false;
            }
        } else if in_timer {
            if let Some((lhs, rhs)) = split_qml_property_assignment(trimmed)
                && lhs.trim() == "running"
                && rhs.trim().trim_end_matches(';') == "true"
            {
                warnings.push(ContractIssue {
                    rule: "thermal-timer-visibility",
                    severity: "warning",
                    file: file_label.to_string(),
                    line: lineno,
                    message: "Timer con 'running: true' fijo; condiciona a '&& root.visible' para mantener 0% CPU cuando no es visible".to_string(),
                });
            }
            timer_depth = timer_depth
                .saturating_add(line.matches('{').count())
                .saturating_sub(line.matches('}').count());
            if timer_depth == 0 {
                in_timer = false;
            }
        }
    }
}

fn split_qml_property_assignment(line: &str) -> Option<(&str, &str)> {
    let mut in_quote: Option<u8> = None;
    let mut paren_depth = 0usize;
    let bytes = line.as_bytes();
    let mut i = 0usize;
    while i < bytes.len() {
        let b = bytes[i];
        if let Some(q) = in_quote {
            if b == b'\\' {
                i += 2;
                continue;
            }
            if b == q {
                in_quote = None;
            }
            i += 1;
            continue;
        }
        match b {
            b'"' | b'\'' => in_quote = Some(b),
            b'(' | b'[' => paren_depth += 1,
            b')' | b']' => paren_depth = paren_depth.saturating_sub(1),
            b':' if paren_depth == 0 => {
                let lhs = line[..i].trim();
                let rhs = &line[i + 1..];
                if lhs.is_empty()
                    || lhs.contains('?')
                    || lhs.contains("http")
                    || lhs.contains("file")
                    || lhs.starts_with("case ")
                    || lhs.starts_with("default")
                {
                    return None;
                }
                return Some((lhs, rhs));
            }
            _ => {}
        }
        i += 1;
    }
    None
}

fn extract_quoted_literal(rhs: &str) -> Option<&str> {
    let t = rhs.trim();
    if t.len() >= 2 && t.starts_with('"') && t[1..].find('"') == Some(t.len() - 2) {
        return Some(&t[1..t.len() - 1]);
    }
    if t.len() >= 2 && t.starts_with('\'') && t[1..].find('\'') == Some(t.len() - 2) {
        return Some(&t[1..t.len() - 1]);
    }
    None
}

fn check_duplicate_outer_frame(
    stripped: &str,
    file_label: &str,
    errors: &mut Vec<ContractIssue>,
) {
    let mut depth = 0usize;
    let mut in_direct_rect = false;
    let mut rect_start_line = 0usize;
    let mut rect_anchors_fill_parent = false;
    let mut rect_opaque_color = false;

    for (idx, line) in stripped.lines().enumerate() {
        let lineno = idx + 1;
        let trimmed = line.trim();
        let opens = count_braces_outside_strings(line, b'{');
        let closes = count_braces_outside_strings(line, b'}');

        if depth == 1 && !in_direct_rect && opens > 0 && is_direct_rectangle_open(trimmed) {
            in_direct_rect = true;
            rect_start_line = lineno;
            rect_anchors_fill_parent = false;
            rect_opaque_color = false;
        }

        if in_direct_rect
            && depth == 2
            && let Some((lhs, rhs)) = split_qml_property_assignment(trimmed)
        {
            let prop = lhs.trim();
            let val = rhs.trim().trim_end_matches(';').trim();
            if prop == "anchors.fill" && val == "parent" {
                rect_anchors_fill_parent = true;
            } else if prop == "color" && val != "\"transparent\"" && val != "'transparent'" {
                rect_opaque_color = true;
            }
        }

        depth = depth.saturating_add(opens).saturating_sub(closes);

        if in_direct_rect && depth <= 1 {
            if rect_anchors_fill_parent && rect_opaque_color {
                errors.push(ContractIssue {
                    rule: "no-duplicate-outer-frame",
                    severity: "error",
                    file: file_label.to_string(),
                    line: rect_start_line,
                    message: "Widget.qml ya vive dentro de DesktopWidgetFrame (NimboWaveVessel); elimina el Rectangle opaco con anchors.fill: parent para no duplicar marcos".to_string(),
                });
            }
            in_direct_rect = false;
        }
    }
}

fn count_braces_outside_strings(line: &str, target: u8) -> usize {
    let mut count = 0usize;
    let mut in_quote: Option<u8> = None;
    let bytes = line.as_bytes();
    let mut i = 0usize;
    while i < bytes.len() {
        let b = bytes[i];
        if let Some(q) = in_quote {
            if b == b'\\' {
                i += 2;
                continue;
            }
            if b == q {
                in_quote = None;
            }
            i += 1;
            continue;
        }
        if b == b'"' || b == b'\'' {
            in_quote = Some(b);
        } else if b == target {
            count += 1;
        }
        i += 1;
    }
    count
}

fn is_direct_rectangle_open(trimmed: &str) -> bool {
    let before_brace = trimmed.split('{').next().unwrap_or("").trim();
    before_brace == "Rectangle" || before_brace.ends_with(".Rectangle")
}

fn has_theme_property_declaration(stripped: &str) -> bool {
    for line in stripped.lines() {
        let t = line.trim();
        if t.contains("property ") && t.contains(" theme") {
            let tokens: Vec<&str> = t
                .split(|c: char| !c.is_ascii_alphanumeric() && c != '_')
                .filter(|s| !s.is_empty())
                .collect();
            if tokens.windows(3).any(|w| w[0] == "property" && w[2] == "theme") {
                return true;
            }
        }
    }
    false
}

fn count_nimbo_theme_tokens(stripped: &str) -> usize {
    NIMBO_THEME_TOKENS
        .iter()
        .filter(|tok| stripped.contains(**tok))
        .count()
}

pub fn find_qt6_qmllint() -> Option<PathBuf> {
    for cand in [
        "/usr/lib/qt6/bin/qmllint",
        "/usr/lib64/qt6/bin/qmllint",
    ] {
        let p = Path::new(cand);
        if p.is_file() && is_qmllint_qt6(p) {
            return Some(p.to_path_buf());
        }
    }
    for bin_name in ["qmllint6", "qmllint"] {
        if which_exists(bin_name) {
            let p = PathBuf::from(bin_name);
            if is_qmllint_qt6(&p) {
                return Some(p);
            }
        }
    }
    None
}

fn is_qmllint_qt6(bin: &Path) -> bool {
    Command::new(bin)
        .arg("--version")
        .output()
        .ok()
        .is_some_and(|out| {
            let combined = format!(
                "{}{}",
                String::from_utf8_lossy(&out.stdout),
                String::from_utf8_lossy(&out.stderr)
            );
            combined.contains(" 6.") || combined.starts_with("qmllint 6.")
        })
}

pub fn validate_plugin_dir(plugin_dir: &Path, run_qmllint: bool) -> PluginValidationReport {
    let fallback_id = plugin_dir
        .file_name()
        .and_then(|s| s.to_str())
        .unwrap_or("")
        .to_string();
    let fallback_id_valid = is_valid_plugin_id(&fallback_id);
    let mut errors: Vec<ContractIssue> = Vec::new();
    let mut warnings: Vec<ContractIssue> = Vec::new();
    let mut files_checked: Vec<PathBuf> = Vec::new();

    let Ok(canon_dir) = fs::canonicalize(plugin_dir) else {
        errors.push(ContractIssue {
            rule: "plugin-dir",
            severity: "error",
            file: ".".to_string(),
            line: 1,
            message: format!("Directorio inexistente: {}", plugin_dir.display()),
        });
        return PluginValidationReport {
            ok: false,
            id: fallback_id,
            plugin_dir: plugin_dir.to_path_buf(),
            files_checked,
            errors,
            warnings,
            qmllint_checked: false,
            summary: "Directorio del plugin inexistente".to_string(),
        };
    };

    let manifest_path = plugin_dir.join("manifest.json");
    let manifest_ok = fs::canonicalize(&manifest_path)
        .ok()
        .filter(|c| c.starts_with(&canon_dir) && c.is_file());

    let mut effective_id = fallback_id.clone();
    let plugin_type: String;
    let mut widget_entry_canon: Option<PathBuf> = None;
    let mut bar_entry_canon: Option<PathBuf> = None;

    match manifest_ok {
        None => {
            errors.push(ContractIssue {
                rule: "manifest-missing",
                severity: "error",
                file: "manifest.json".to_string(),
                line: 1,
                message: "Falta manifest.json o apunta fuera del directorio del plugin".to_string(),
            });
        }
        Some(canon_manifest) => {
            files_checked.push(canon_manifest.clone());
            match fs::read_to_string(&canon_manifest).ok().and_then(|r| parse_json(&r).ok()) {
                None => {
                    errors.push(ContractIssue {
                        rule: "manifest-json",
                        severity: "error",
                        file: "manifest.json".to_string(),
                        line: 1,
                        message: "manifest.json no es JSON RFC 8259 válido".to_string(),
                    });
                }
                Some(val) => {
                    let Some(obj) = val.as_object() else {
                        errors.push(ContractIssue {
                            rule: "manifest-json",
                            severity: "error",
                            file: "manifest.json".to_string(),
                            line: 1,
                            message: "manifest.json debe ser un objeto JSON".to_string(),
                        });
                        return finalize_validation(
                            effective_id,
                            canon_dir,
                            files_checked,
                            errors,
                            warnings,
                            false,
                        );
                    };

                    match obj.get("id") {
                        Some(id_val) => match id_val.as_str() {
                            Some(s) if is_valid_plugin_id(s) => effective_id = s.to_string(),
                            _ => errors.push(ContractIssue {
                                rule: "manifest-id",
                                severity: "error",
                                file: "manifest.json".to_string(),
                                line: 1,
                                message: "Campo 'id' en manifest.json inválido".to_string(),
                            }),
                        },
                        None => {
                            if !fallback_id_valid {
                                errors.push(ContractIssue {
                                    rule: "manifest-id",
                                    severity: "error",
                                    file: "manifest.json".to_string(),
                                    line: 1,
                                    message: format!("Nombre de carpeta '{fallback_id}' no cumple ^[a-z0-9][a-z0-9_-]{{0,39}}$ y falta campo 'id'"),
                                });
                            }
                        }
                    }

                    let icon = obj
                        .get("icon")
                        .and_then(JsonValue::as_str)
                        .map(str::trim)
                        .filter(|s| !s.is_empty())
                        .unwrap_or("sparkles");
                    if contains_unicode_emoji(icon).is_some() || !is_valid_nimbo_icon(icon) {
                        errors.push(ContractIssue {
                            rule: "nimbo-icon-name",
                            severity: "error",
                            file: "manifest.json".to_string(),
                            line: 1,
                            message: format!(
                                "Icono '{icon}' no existe en el catálogo NimboIcon (usa nombres como clock, globe, zap, check, sparkles...)"
                            ),
                        });
                    }

                    plugin_type = match obj
                        .get("type")
                        .and_then(JsonValue::as_str)
                        .map(str::trim)
                        .map(str::to_ascii_lowercase)
                        .as_deref()
                    {
                        Some("bar") => "bar",
                        Some("both") => "both",
                        _ => "widget",
                    }
                    .to_string();

                    let entry_rel = obj
                        .get("entry")
                        .and_then(JsonValue::as_str)
                        .map(str::trim)
                        .filter(|s| !s.is_empty())
                        .unwrap_or("Widget.qml");
                    let bar_entry_rel = obj
                        .get("barEntry")
                        .and_then(JsonValue::as_str)
                        .map(str::trim)
                        .filter(|s| !s.is_empty())
                        .unwrap_or("BarPill.qml");

                    if plugin_type == "widget" || plugin_type == "both" {
                        match resolve_safe_qml_entry(plugin_dir, &canon_dir, entry_rel) {
                            Some(p) => widget_entry_canon = Some(p),
                            None => errors.push(ContractIssue {
                                rule: "manifest-entry",
                                severity: "error",
                                file: "manifest.json".to_string(),
                                line: 1,
                                message: format!("Entrada de widget inválida o inexistente: '{entry_rel}'"),
                            }),
                        }
                    }
                    if plugin_type == "bar" || plugin_type == "both" {
                        match resolve_safe_qml_entry(plugin_dir, &canon_dir, bar_entry_rel) {
                            Some(p) => bar_entry_canon = Some(p),
                            None => errors.push(ContractIssue {
                                rule: "manifest-bar-entry",
                                severity: "error",
                                file: "manifest.json".to_string(),
                                line: 1,
                                message: format!("Entrada de barra inválida o inexistente: '{bar_entry_rel}'"),
                            }),
                        }
                    }
                }
            }
        }
    }

    let mut qml_files: Vec<PathBuf> = Vec::new();
    collect_plugin_qml_files(&canon_dir, &canon_dir, &mut qml_files, &mut errors);

    for qml_path in &qml_files {
        files_checked.push(qml_path.clone());
        let rel_label = qml_path
            .strip_prefix(&canon_dir)
            .unwrap_or(qml_path)
            .to_string_lossy()
            .into_owned();
        let Ok(raw) = fs::read_to_string(qml_path) else {
            errors.push(ContractIssue {
                rule: "qml-read",
                severity: "error",
                file: rel_label,
                line: 1,
                message: "No se pudo leer el archivo QML como UTF-8".to_string(),
            });
            continue;
        };

        let stripped = strip_qml_comments_preserving_lines(&raw);
        check_qt_color_calls(&stripped, &rel_label, &mut errors);
        check_line_properties_and_tokens(&stripped, &rel_label, &mut errors, &mut warnings);

        let is_widget_entry = widget_entry_canon.as_ref().is_some_and(|w| w == qml_path);
        let is_bar_entry = bar_entry_canon.as_ref().is_some_and(|b| b == qml_path);

        if is_widget_entry {
            check_duplicate_outer_frame(&stripped, &rel_label, &mut errors);
        }

        if is_widget_entry || is_bar_entry {
            if !has_theme_property_declaration(&stripped) {
                errors.push(ContractIssue {
                    rule: "theme-binding-required",
                    severity: "error",
                    file: rel_label.clone(),
                    line: 1,
                    message: "Falta declarar 'required property var theme' (o 'property var theme') para heredar tokens NimboTheme".to_string(),
                });
            }
            let token_count = count_nimbo_theme_tokens(&stripped);
            if token_count < 2 {
                errors.push(ContractIssue {
                    rule: "theme-tokens-required",
                    severity: "error",
                    file: rel_label.clone(),
                    line: 1,
                    message: format!("Debe consumir al menos 2 tokens de color/tipografía de NimboTheme (detectados: {token_count})"),
                });
            }
            if !stripped.contains("nimboIconUrl") && !stripped.contains("NimboIcon") {
                warnings.push(ContractIssue {
                    rule: "nimbo-icon-contract",
                    severity: "warning",
                    file: rel_label,
                    line: 1,
                    message: "No integra iconografía vectorial NimboIcon (usa theme.nimboIconUrl en un Loader NimboGlyph)".to_string(),
                });
            }
        }
    }

    let mut qmllint_checked = false;
    if run_qmllint
        && !qml_files.is_empty()
        && let Some(qmllint_bin) = find_qt6_qmllint()
    {
        qmllint_checked = true;
        for qml_path in &qml_files {
            let rel_label = qml_path
                .strip_prefix(&canon_dir)
                .unwrap_or(qml_path)
                .to_string_lossy()
                .into_owned();
            if let Ok(out) = Command::new(&qmllint_bin).arg(qml_path).output() {
                let stderr_text = String::from_utf8_lossy(&out.stderr).trim().to_string();
                let stdout_text = String::from_utf8_lossy(&out.stdout).trim().to_string();
                let combined = if stderr_text.is_empty() {
                    stdout_text
                } else {
                    stderr_text
                };
                if !out.status.success() {
                    errors.push(ContractIssue {
                        rule: "qmllint",
                        severity: "error",
                        file: rel_label,
                        line: 1,
                        message: combined.lines().next().unwrap_or("Error qmllint Qt6").to_string(),
                    });
                } else if combined.contains("Warning:") {
                    warnings.push(ContractIssue {
                        rule: "qmllint-warning",
                        severity: "warning",
                        file: rel_label,
                        line: 1,
                        message: combined.lines().next().unwrap_or("Aviso qmllint Qt6").to_string(),
                    });
                }
            }
        }
    }

    finalize_validation(
        effective_id,
        canon_dir,
        files_checked,
        errors,
        warnings,
        qmllint_checked,
    )
}

fn finalize_validation(
    id: String,
    plugin_dir: PathBuf,
    files_checked: Vec<PathBuf>,
    errors: Vec<ContractIssue>,
    warnings: Vec<ContractIssue>,
    qmllint_checked: bool,
) -> PluginValidationReport {
    let ok = errors.is_empty();
    let summary = if errors.is_empty() && warnings.is_empty() {
        "Contrato visual 100% Nimbo cumplido".to_string()
    } else if errors.is_empty() {
        format!("{} aviso(s) de contrato visual", warnings.len())
    } else {
        format!(
            "{} error(es), {} aviso(s) ({})",
            errors.len(),
            warnings.len(),
            errors[0].rule
        )
    };
    PluginValidationReport {
        ok,
        id,
        plugin_dir,
        files_checked,
        errors,
        warnings,
        qmllint_checked,
        summary,
    }
}

#[cfg(test)]
pub fn init_plugin_in(
    plugins_dir: &Path,
    id: &str,
    with_bar: bool,
) -> Result<PluginInitOutcome, String> {
    init_plugin_from_template_in(plugins_dir, id, "pomodoro", with_bar, false, false)
}

pub fn init_plugin_from_template_in(
    plugins_dir: &Path,
    id: &str,
    template_id: &str,
    force_bar: bool,
    force_overwrite: bool,
    dry_run: bool,
) -> Result<PluginInitOutcome, String> {
    if !is_valid_plugin_id(id) {
        return Err(format!(
            "ID de plugin inválido '{id}'. Debe cumplir ^[a-z0-9][a-z0-9_-]{{0,39}}$."
        ));
    }

    let Some(spec) = find_catalog_plugin(template_id) else {
        let valid = PLUGIN_CATALOG
            .iter()
            .map(|c| c.id)
            .collect::<Vec<_>>()
            .join(", ");
        return Err(format!(
            "Plantilla desconocida '{template_id}'. Disponibles: {valid}"
        ));
    };

    let include_bar = force_bar || spec.has_bar;
    let effective_type = if spec.plugin_type == "bar" {
        "bar"
    } else if include_bar {
        "both"
    } else {
        "widget"
    }
    .to_string();

    let plugin_dir = plugins_dir.join(id);
    if !dry_run {
        fs::create_dir_all(&plugin_dir).map_err(|e| {
            format!(
                "No se pudo crear el directorio del plugin {}: {e}",
                plugin_dir.display()
            )
        })?;
    }

    let mut targets: Vec<(PathBuf, String)> = vec![(
        plugin_dir.join("manifest.json"),
        render_manifest_json(id, spec, &effective_type),
    )];
    if effective_type == "widget" || effective_type == "both" {
        targets.push((
            plugin_dir.join("Widget.qml"),
            render_template_widget_qml(spec.id),
        ));
    }
    if effective_type == "bar" || effective_type == "both" {
        targets.push((
            plugin_dir.join("BarPill.qml"),
            render_template_bar_pill_qml(spec.id),
        ));
    }

    let mut created = Vec::new();
    let mut preserved = Vec::new();

    for (path, content) in targets {
        let exists = fs::symlink_metadata(&path).is_ok();
        if exists && !force_overwrite {
            preserved.push(path);
            continue;
        }
        if !dry_run {
            write_file_maybe_force(&path, &content, force_overwrite)?;
        }
        created.push(path);
    }

    let validation = if !dry_run {
        validate_plugin_dir(&plugin_dir, false)
    } else {
        PluginValidationReport {
            ok: true,
            id: id.to_string(),
            plugin_dir: plugin_dir.clone(),
            files_checked: Vec::new(),
            errors: Vec::new(),
            warnings: Vec::new(),
            qmllint_checked: false,
            summary: "Plantilla nativa 100% Nimbo (dry-run)".to_string(),
        }
    };

    Ok(PluginInitOutcome {
        id: id.to_string(),
        template: spec.id.to_string(),
        plugin_type: effective_type,
        plugin_dir,
        dry_run,
        created,
        preserved,
        validation,
    })
}

pub fn install_plugin_in(
    repo_root: &Path,
    plugins_dir: &Path,
    source: &str,
    opts: &InstallPluginOpts,
) -> Result<PluginInstallOutcome, String> {
    if let Some(spec) = find_catalog_plugin(source) {
        let target_id = opts.id_override.as_deref().unwrap_or(spec.id);
        let init_out = init_plugin_from_template_in(
            plugins_dir,
            target_id,
            spec.id,
            opts.force_bar,
            opts.force_overwrite,
            opts.dry_run,
        )?;
        let final_validation = if !opts.dry_run && opts.run_qmllint {
            validate_plugin_dir(&init_out.plugin_dir, true)
        } else {
            init_out.validation
        };
        if !final_validation.ok {
            return Err(format!(
                "El plugin '{}' no cumple el contrato visual Nimbo: {}",
                target_id, final_validation.summary
            ));
        }

        let mut enabled_state = false;
        if opts.enable && !opts.dry_run {
            let tog = set_plugin_enabled_state(repo_root, plugins_dir, target_id, true, !opts.no_reload)?;
            enabled_state = tog.enabled;
        } else if opts.enable && opts.dry_run {
            enabled_state = true;
        }

        return Ok(PluginInstallOutcome {
            id: init_out.id,
            source: spec.id.to_string(),
            source_kind: "catalog",
            plugin_type: init_out.plugin_type,
            plugin_dir: init_out.plugin_dir,
            dry_run: opts.dry_run,
            enabled: enabled_state,
            created: init_out.created,
            preserved: init_out.preserved,
            validation: final_validation,
        });
    }

    // Instalación desde directorio local: validar contrato visual ANTES de copiar archivos
    let src_dir = expand_home(source);
    if !src_dir.is_dir() {
        return Err(format!(
            "'{source}' no es un plugin del catálogo ni un directorio local existente."
        ));
    }

    let report = validate_plugin_dir(&src_dir, opts.run_qmllint);
    if !report.ok {
        let details = report
            .errors
            .iter()
            .map(|e| format!("{}:{} [{}] {}", e.file, e.line, e.rule, e.message))
            .collect::<Vec<_>>()
            .join("; ");
        return Err(format!(
            "Instalación rechazada por contrato visual Nimbo: {details}"
        ));
    }

    let target_id = opts
        .id_override
        .clone()
        .unwrap_or_else(|| report.id.clone());
    if !is_valid_plugin_id(&target_id) {
        return Err(format!(
            "ID destino inválido '{target_id}'. Debe cumplir ^[a-z0-9][a-z0-9_-]{{0,39}}$."
        ));
    }

    let canon_src = fs::canonicalize(&src_dir)
        .map_err(|e| format!("Error resolviendo {}: {e}", src_dir.display()))?;
    let dest_dir = plugins_dir.join(&target_id);

    let mut copy_pairs: Vec<(PathBuf, PathBuf)> = Vec::new();
    collect_safe_copy_files(&canon_src, &canon_src, &dest_dir, &mut copy_pairs)?;

    if copy_pairs.is_empty() {
        return Err(format!(
            "No se encontraron archivos regulares válidos en {}",
            src_dir.display()
        ));
    }

    let mut created = Vec::new();
    let mut preserved = Vec::new();
    if !opts.dry_run {
        fs::create_dir_all(&dest_dir)
            .map_err(|e| format!("Error creando {}: {e}", dest_dir.display()))?;
    }

    for (src_file, dst_file) in copy_pairs {
        let exists = fs::symlink_metadata(&dst_file).is_ok();
        if exists && !opts.force_overwrite {
            preserved.push(dst_file);
            continue;
        }
        if !opts.dry_run {
            if let Some(p) = dst_file.parent() {
                fs::create_dir_all(p)
                    .map_err(|e| format!("Error creando {}: {e}", p.display()))?;
            }
            let bytes = fs::read(&src_file)
                .map_err(|e| format!("Error leyendo {}: {e}", src_file.display()))?;
            theme::write_atomic_synced(&dst_file, &bytes)?;
        }
        created.push(dst_file);
    }

    let post_validation = if !opts.dry_run {
        let rep = validate_plugin_dir(&dest_dir, opts.run_qmllint);
        if !rep.ok {
            return Err(format!(
                "Validación posterior falló en {}: {}",
                dest_dir.display(),
                rep.summary
            ));
        }
        rep
    } else {
        report
    };

    let desc_type = load_plugin_from_dir(&if opts.dry_run { canon_src } else { dest_dir.clone() })
        .map(|d| d.plugin_type)
        .unwrap_or_else(|| "widget".to_string());

    let mut enabled_state = false;
    if opts.enable && !opts.dry_run {
        let tog = set_plugin_enabled_state(repo_root, plugins_dir, &target_id, true, !opts.no_reload)?;
        enabled_state = tog.enabled;
    } else if opts.enable && opts.dry_run {
        enabled_state = true;
    }

    Ok(PluginInstallOutcome {
        id: target_id,
        source: source.to_string(),
        source_kind: "local",
        plugin_type: desc_type,
        plugin_dir: dest_dir,
        dry_run: opts.dry_run,
        enabled: enabled_state,
        created,
        preserved,
        validation: post_validation,
    })
}

#[derive(Debug, Clone, Default)]
pub struct InstallPluginOpts {
    pub id_override: Option<String>,
    pub force_bar: bool,
    pub enable: bool,
    pub force_overwrite: bool,
    pub dry_run: bool,
    pub run_qmllint: bool,
    pub no_reload: bool,
}

fn collect_safe_copy_files(
    dir: &Path,
    canon_root: &Path,
    dest_base: &Path,
    out: &mut Vec<(PathBuf, PathBuf)>,
) -> Result<(), String> {
    let mut entries: Vec<PathBuf> = fs::read_dir(dir)
        .map_err(|e| format!("Error leyendo {}: {e}", dir.display()))?
        .flatten()
        .map(|e| e.path())
        .collect();
    entries.sort();

    for path in entries {
        let fname = path.file_name().and_then(|s| s.to_str()).unwrap_or("");
        if fname.is_empty() || fname.starts_with('.') {
            continue;
        }
        let meta = fs::symlink_metadata(&path)
            .map_err(|e| format!("Error inspeccionando {}: {e}", path.display()))?;
        if meta.file_type().is_symlink() {
            return Err(format!(
                "Symlink no permitido al copiar plugin local: {}",
                path.display()
            ));
        }
        let rel = path
            .strip_prefix(canon_root)
            .map_err(|_| "Ruta inesperada fuera del directorio fuente".to_string())?;
        if meta.is_dir() {
            collect_safe_copy_files(&path, canon_root, dest_base, out)?;
        } else if meta.is_file() {
            out.push((path.clone(), dest_base.join(rel)));
        }
    }
    Ok(())
}

pub fn set_plugin_enabled_state(
    repo_root: &Path,
    plugins_dir: &Path,
    id: &str,
    want_enabled: bool,
    reload: bool,
) -> Result<PluginToggleOutcome, String> {
    let clean = id.trim().to_ascii_lowercase();
    if !is_valid_plugin_id(&clean) {
        return Err(format!(
            "ID de plugin inválido '{id}'. Debe cumplir ^[a-z0-9][a-z0-9_-]{{0,39}}$."
        ));
    }

    let mut validation = None;
    if want_enabled {
        let pdir = plugins_dir.join(&clean);
        if load_plugin_from_dir(&pdir).is_none() {
            return Err(format!(
                "No se encontró un plugin válido con ID '{clean}' en {}",
                plugins_dir.display()
            ));
        }
        let report = validate_plugin_dir(&pdir, false);
        if !report.ok {
            return Err(format!(
                "Plugin '{clean}' incumple el contrato visual Nimbo ({}): ejecuta 'nimbo plugins validate {clean}'",
                report.summary
            ));
        }
        validation = Some(report);
    }

    let mut list = read_enabled_plugin_set(repo_root);
    let pos = list.iter().position(|x| x == &clean);
    if want_enabled {
        if pos.is_none() {
            list.push(clean.clone());
        }
    } else if let Some(idx) = pos {
        list.remove(idx);
    }

    let joined = list.join(",");
    theme::set_config_key_opts(repo_root, "widgets.enabled_plugins", &joined, false)?;
    if reload {
        theme::notify_quickshell_reload(repo_root);
    }

    Ok(PluginToggleOutcome {
        ok: true,
        id: clean,
        enabled: want_enabled,
        enabled_plugins: list,
        reloaded: reload,
        validation,
    })
}

pub fn run_plugins_cli(repo_root: &Path, cli: &PluginsCliArgs, json: bool) {
    let plugins_dir = default_plugins_dir();
    match cli.sub.as_str() {
        "list" | "ls" => {
            let enabled = read_enabled_plugin_set(repo_root);
            let report = scan_plugins_with_enabled(&plugins_dir, &enabled);
            if json {
                println!("{}", report.to_json());
                return;
            }
            println!(
                "=== NIMBO PLUGINS ({} en {}) ===",
                report.plugins.len(),
                report.plugins_dir.display()
            );
            if report.plugins.is_empty() {
                println!("  Sin plugins válidos instalados. Usa 'nimbo plugins catalog' o 'nimbo plugins install <nombre>'.");
                return;
            }
            println!(
                "  {:<16} | {:<16} | {:<7} | {:<7} | {:<8} | DESCRIPCION",
                "ID", "NOMBRE", "TIPO", "ESTADO", "CONTRATO"
            );
            for p in &report.plugins {
                let st = if p.enabled { "ON" } else { "off" };
                let ct = if p.contract_ok {
                    "OK".to_string()
                } else {
                    format!("{} err", p.contract_errors)
                };
                println!(
                    "  {:<16} | {:<16} | {:<7} | {:<7} | {:<8} | {}",
                    p.id, p.name, p.plugin_type, st, ct, p.description
                );
            }
        }
        "catalog" | "cat" => {
            if json {
                let items = PLUGIN_CATALOG
                    .iter()
                    .copied()
                    .map(CatalogPluginSpec::to_json)
                    .collect::<Vec<_>>()
                    .join(",");
                println!("{{\"ok\":true,\"plugins\":[{items}]}}");
                return;
            }
            println!("=== NIMBO NATIVE PLUGIN CATALOG ({} plantillas 100% NimboTheme) ===", PLUGIN_CATALOG.len());
            println!(
                "  {:<14} | {:<16} | {:<6} | {:<9} | DESCRIPCION",
                "ID", "NOMBRE", "TIPO", "TAMANO"
            );
            for c in PLUGIN_CATALOG {
                println!(
                    "  {:<14} | {:<16} | {:<6} | {:>3}x{:<5} | {}",
                    c.id, c.name, c.plugin_type, c.width, c.height, c.description
                );
            }
            println!("\nInstalar: nimbo plugins install <id> [--enable] [--json]");
        }
        "install" | "add" => {
            let Some(ref source) = cli.target else {
                emit_plugin_err(
                    json,
                    "Uso: nimbo plugins install <plantilla|ruta> [--id <id>] [--bar] [--enable] [--force] [--dry-run] [--no-qmllint] [--json]",
                );
            };
            let opts = InstallPluginOpts {
                id_override: cli.id.clone(),
                force_bar: cli.bar,
                enable: cli.enable,
                force_overwrite: cli.force,
                dry_run: cli.dry_run,
                run_qmllint: !cli.no_qmllint,
                no_reload: cli.no_reload,
            };
            match install_plugin_in(repo_root, &plugins_dir, source, &opts) {
                Ok(out) => {
                    if json {
                        println!("{}", out.to_json());
                    } else {
                        let tag = if out.dry_run { "[DRY-RUN] " } else { "" };
                        println!(
                            "=== {tag}PLUGIN '{}' INSTALADO ({}, origen={}, contrato={}) ===",
                            out.id,
                            out.plugin_type,
                            out.source_kind,
                            if out.validation.ok { "OK" } else { "ERROR" }
                        );
                        for p in &out.created {
                            println!("  [+] creado    : {}", p.display());
                        }
                        for p in &out.preserved {
                            println!("  [=] preservado: {} (usa --force para sobrescribir)", p.display());
                        }
                        if out.enabled {
                            println!("  [*] habilitado en widgets.enabled_plugins");
                        }
                    }
                }
                Err(e) => emit_plugin_err(json, &e),
            }
        }
        "init" => {
            let Some(id) = cli.id.as_deref() else {
                emit_plugin_err(
                    json,
                    "Uso: nimbo plugins init <id> [--template <pomodoro|world-clock|countdown|habits>] [--bar] [--force] [--dry-run] [--json]",
                );
            };
            let tmpl = cli.template.as_deref().unwrap_or("pomodoro");
            match init_plugin_from_template_in(
                &plugins_dir,
                id,
                tmpl,
                cli.bar,
                cli.force,
                cli.dry_run,
            ) {
                Ok(outcome) => {
                    if json {
                        println!("{}", outcome.to_json());
                    } else {
                        println!(
                            "Plugin '{}' ({}, plantilla={}) listo en {}",
                            outcome.id,
                            outcome.plugin_type,
                            outcome.template,
                            outcome.plugin_dir.display()
                        );
                        for p in &outcome.created {
                            println!("  [+] creado    : {}", p.display());
                        }
                        for p in &outcome.preserved {
                            println!("  [=] preservado: {}", p.display());
                        }
                    }
                }
                Err(err) => emit_plugin_err(json, &err),
            }
        }
        "enable" | "on" => {
            let Some(ref target_id) = cli.target else {
                emit_plugin_err(json, "Uso: nimbo plugins enable <id> [--no-reload] [--json]");
            };
            match set_plugin_enabled_state(repo_root, &plugins_dir, target_id, true, !cli.no_reload) {
                Ok(out) => {
                    if json {
                        println!("{}", out.to_json());
                    } else {
                        println!(
                            "Plugin '{}' habilitado (activos: {}).",
                            out.id,
                            if out.enabled_plugins.is_empty() {
                                "ninguno".to_string()
                            } else {
                                out.enabled_plugins.join(", ")
                            }
                        );
                    }
                }
                Err(e) => emit_plugin_err(json, &e),
            }
        }
        "disable" | "off" => {
            let Some(ref target_id) = cli.target else {
                emit_plugin_err(json, "Uso: nimbo plugins disable <id> [--no-reload] [--json]");
            };
            match set_plugin_enabled_state(repo_root, &plugins_dir, target_id, false, !cli.no_reload) {
                Ok(out) => {
                    if json {
                        println!("{}", out.to_json());
                    } else {
                        println!(
                            "Plugin '{}' deshabilitado (activos: {}).",
                            out.id,
                            if out.enabled_plugins.is_empty() {
                                "ninguno".to_string()
                            } else {
                                out.enabled_plugins.join(", ")
                            }
                        );
                    }
                }
                Err(e) => emit_plugin_err(json, &e),
            }
        }
        "validate" | "lint" | "check" => {
            let run_qmllint = !cli.no_qmllint;
            let reports: Vec<PluginValidationReport> = if let Some(ref tgt) = cli.target {
                let as_path = expand_home(tgt);
                let target_dir = if as_path.is_dir() {
                    as_path
                } else {
                    plugins_dir.join(tgt)
                };
                vec![validate_plugin_dir(&target_dir, run_qmllint)]
            } else {
                let mut reps = Vec::new();
                if let Ok(entries) = fs::read_dir(&plugins_dir) {
                    let mut dirs: Vec<PathBuf> = entries
                        .flatten()
                        .map(|e| e.path())
                        .filter(|p| p.is_dir())
                        .collect();
                    dirs.sort();
                    for d in dirs {
                        reps.push(validate_plugin_dir(&d, run_qmllint));
                    }
                }
                reps
            };

            let failed_count = reports
                .iter()
                .filter(|r| !r.ok || (cli.strict && !r.warnings.is_empty()))
                .count();
            let all_ok = failed_count == 0;

            if json {
                let items = reports
                    .iter()
                    .map(PluginValidationReport::to_json)
                    .collect::<Vec<_>>()
                    .join(",");
                println!(
                    "{{\"ok\":{},\"strict\":{},\"checked\":{},\"failed\":{},\"reports\":[{}]}}",
                    all_ok,
                    cli.strict,
                    reports.len(),
                    failed_count,
                    items,
                );
            } else {
                println!(
                    "=== NIMBO PLUGIN VISUAL CONTRACT ({} auditados, strict={}) ===",
                    reports.len(),
                    cli.strict
                );
                if reports.is_empty() {
                    println!("  Sin plugins instalados en {}", plugins_dir.display());
                }
                for r in &reports {
                    let pass = r.ok && (!cli.strict || r.warnings.is_empty());
                    println!(
                        "  [{}] {} — {}",
                        if pass { "OK" } else { "FAIL" },
                        r.id,
                        r.summary
                    );
                    for e in &r.errors {
                        println!("    ERROR {}:{} [{}] {}", e.file, e.line, e.rule, e.message);
                    }
                    for w in &r.warnings {
                        println!("    AVISO {}:{} [{}] {}", w.file, w.line, w.rule, w.message);
                    }
                }
            }

            if !all_ok {
                std::process::exit(1);
            }
        }
        "help" => {
            println!("Subcomandos de nimbo plugins:");
            println!("  nimbo plugins list [--json]            Lista plugins instalados + estado del contrato visual");
            println!("  nimbo plugins catalog [--json]         Lista plantillas nativas 100% NimboTheme");
            println!("  nimbo plugins install <plantilla|dir> [--id <id>] [--bar] [--enable] [--force] [--dry-run] [--no-qmllint] [--json]");
            println!("                                         Instala plantilla del catálogo o directorio local validado");
            println!("  nimbo plugins init <id> [--template <name>] [--bar] [--force] [--dry-run] [--json]");
            println!("                                         Crea plantilla QML nativa de Nimbo");
            println!("  nimbo plugins enable <id> [--no-reload] [--json]");
            println!("  nimbo plugins disable <id> [--no-reload] [--json]");
            println!("  nimbo plugins validate [id|dir] [--strict] [--no-qmllint] [--json]");
            println!("                                         Valida 0 #hex, 0 RGBA fijos, tokens NimboTheme y Qt6 qmllint");
        }
        other => emit_plugin_err(
            json,
            &format!(
                "Subcomando de plugins desconocido: '{other}'. Usa list, catalog, install, init, enable, disable o validate."
            ),
        ),
    }
}

fn emit_plugin_err(json: bool, msg: &str) -> ! {
    if json {
        println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(msg));
    } else {
        eprintln!("{msg}");
    }
    std::process::exit(1);
}

fn write_file_maybe_force(path: &Path, content: &str, force: bool) -> Result<(), String> {
    if force {
        theme::write_atomic_synced(path, content.as_bytes())
    } else {
        let mut file = fs::OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(path)
            .map_err(|e| format!("No se pudo crear {}: {e}", path.display()))?;
        file.write_all(content.as_bytes())
            .map_err(|e| format!("No se pudo escribir {}: {e}", path.display()))?;
        Ok(())
    }
}

fn format_path_array(paths: &[PathBuf]) -> String {
    let joined = paths
        .iter()
        .map(|p| format!("\"{}\"", json_escape(&p.to_string_lossy())))
        .collect::<Vec<_>>()
        .join(",");
    format!("[{joined}]")
}

fn human_title_from_id(id: &str) -> String {
    let mut words = Vec::new();
    for part in id.split(['-', '_']).filter(|s| !s.is_empty()) {
        let mut chars = part.chars();
        if let Some(first) = chars.next() {
            let mut w = String::new();
            w.push(first.to_ascii_uppercase());
            w.extend(chars);
            words.push(w);
        }
    }
    if words.is_empty() {
        id.to_string()
    } else {
        words.join(" ")
    }
}

fn render_manifest_json(id: &str, spec: &CatalogPluginSpec, plugin_type: &str) -> String {
    let display_name = if id == spec.id {
        spec.name.to_string()
    } else {
        human_title_from_id(id)
    };
    let bar_line = if plugin_type == "bar" || plugin_type == "both" {
        ",\n  \"barEntry\": \"BarPill.qml\""
    } else {
        ""
    };
    let entry_line = if plugin_type == "widget" || plugin_type == "both" {
        ",\n  \"entry\": \"Widget.qml\""
    } else {
        ""
    };
    format!(
        "{{\n  \"id\": \"{}\",\n  \"name\": \"{}\",\n  \"version\": \"1.0.0\",\n  \"description\": \"{}\",\n  \"icon\": \"{}\",\n  \"type\": \"{}\"{}{},\n  \"width\": {},\n  \"height\": {}\n}}\n",
        json_escape(id),
        json_escape(&display_name),
        json_escape(spec.description),
        json_escape(spec.icon),
        json_escape(plugin_type),
        entry_line,
        bar_line,
        spec.width,
        spec.height,
    )
}

const NIMBO_GLYPH_HELPER_QML: &str = r#"    component NimboGlyph : Loader {
        id: glyph
        property string name: "sparkles"
        property int iconSize: 14
        property color iconColor: root.theme.accent
        implicitWidth: iconSize
        implicitHeight: iconSize
        width: iconSize
        height: iconSize
        active: Boolean(root.theme && root.theme.nimboIconUrl)
        source: active ? root.theme.nimboIconUrl : ""

        Binding {
            target: glyph.item
            property: "name"
            value: glyph.name
            when: Boolean(glyph.item)
        }
        Binding {
            target: glyph.item
            property: "iconSize"
            value: glyph.iconSize
            when: Boolean(glyph.item)
        }
        Binding {
            target: glyph.item
            property: "iconColor"
            value: glyph.iconColor
            when: Boolean(glyph.item)
        }
    }

    function pingHost(kind, power) {
        if (root.pluginHost && typeof root.pluginHost.triggerImpulse === "function") {
            root.pluginHost.triggerImpulse(kind || "tab", power !== undefined ? power : 0.65);
        }
    }"#;

fn render_template_widget_qml(template_id: &str) -> String {
    match template_id {
        "world-clock" => render_world_clock_widget_qml(),
        "countdown" => render_countdown_widget_qml(),
        "habits" => render_habits_widget_qml(),
        _ => render_pomodoro_widget_qml(),
    }
}

fn render_template_bar_pill_qml(template_id: &str) -> String {
    match template_id {
        "world-clock" => render_world_clock_bar_pill_qml(),
        "countdown" => render_countdown_bar_pill_qml(),
        _ => render_pomodoro_bar_pill_qml(),
    }
}

fn render_pomodoro_widget_qml() -> String {
    format!(
        r#"pragma ComponentBehavior: Bound
import QtQuick

Item {{
    id: root

    required property var theme
    property var pluginMeta: null
    property var pluginHost: null

    implicitWidth: 320
    implicitHeight: 176
    width: 320
    height: 176

    property bool runningTimer: false
    property bool isBreak: false
    property int focusSeconds: 25 * 60
    property int breakSeconds: 5 * 60
    property int remainingSeconds: focusSeconds
    property int completedCycles: 0

    readonly property int totalPhaseSeconds: isBreak ? breakSeconds : focusSeconds
    readonly property real progressRatio: totalPhaseSeconds > 0
        ? Math.max(0.0, Math.min(1.0, (totalPhaseSeconds - remainingSeconds) / totalPhaseSeconds))
        : 0.0

{NIMBO_GLYPH_HELPER_QML}

    function formatMMSS(sec) {{
        const safe = Math.max(0, Math.floor(sec));
        const m = Math.floor(safe / 60);
        const s = safe % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }}

    function toggleRun() {{
        runningTimer = !runningTimer;
        pingHost("tab", 0.68);
    }}

    function resetPhase() {{
        runningTimer = false;
        remainingSeconds = isBreak ? breakSeconds : focusSeconds;
        pingHost("submit", 0.52);
    }}

    function setPhase(breakMode) {{
        runningTimer = false;
        isBreak = breakMode;
        remainingSeconds = isBreak ? breakSeconds : focusSeconds;
        pingHost("tab", 0.58);
    }}

    Timer {{
        id: pomodoroTimer
        interval: 1000
        repeat: true
        running: root.runningTimer && root.visible
        onTriggered: {{
            if (root.remainingSeconds > 1) {{
                root.remainingSeconds -= 1;
            }} else if (!root.isBreak) {{
                root.completedCycles += 1;
                root.isBreak = true;
                root.remainingSeconds = root.breakSeconds;
                root.pingHost("submit", 0.90);
            }} else {{
                root.isBreak = false;
                root.remainingSeconds = root.focusSeconds;
                root.pingHost("submit", 0.80);
            }}
        }}
    }}

    Column {{
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Row {{
            width: parent.width
            height: 24
            spacing: 8

            Rectangle {{
                height: 22
                width: Math.max(92, badgeRow.implicitWidth + 14)
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: root.theme.accentSoft
                border.width: 1
                border.color: root.theme.accent

                Row {{
                    id: badgeRow
                    anchors.centerIn: parent
                    spacing: 5

                    NimboGlyph {{
                        name: "clock"
                        iconSize: 11
                        iconColor: root.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }}

                    Text {{
                        text: root.isBreak ? "PAUSA 5m" : "ENFOQUE 25m"
                        color: root.theme.accent
                        font.family: root.theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }}
                }}
            }}

            Text {{
                width: Math.max(36, parent.width - 190)
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: root.completedCycles + "c"
                color: root.theme.textMuted
                font.family: root.theme.fontMono
                font.pixelSize: 10
                font.weight: Font.Bold
            }}

            Rectangle {{
                width: 40
                height: 22
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: !root.isBreak ? root.theme.accent : root.theme.surfaceElevated
                border.width: 1
                border.color: !root.isBreak ? root.theme.accent : root.theme.borderSubtle

                Text {{
                    anchors.centerIn: parent
                    text: "25m"
                    color: !root.isBreak ? root.theme.pureWhite : root.theme.textSecondary
                    font.family: root.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }}

                MouseArea {{
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setPhase(false)
                }}
            }}

            Rectangle {{
                width: 36
                height: 22
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: root.isBreak ? root.theme.accent : root.theme.surfaceElevated
                border.width: 1
                border.color: root.isBreak ? root.theme.accent : root.theme.borderSubtle

                Text {{
                    anchors.centerIn: parent
                    text: "5m"
                    color: root.isBreak ? root.theme.pureWhite : root.theme.textSecondary
                    font.family: root.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }}

                MouseArea {{
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setPhase(true)
                }}
            }}
        }}

        Item {{
            width: parent.width
            height: 54

            Text {{
                id: clockDisplay
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.formatMMSS(root.remainingSeconds)
                color: root.theme.textPrimary
                font.family: root.theme.fontBrand
                font.pixelSize: 38
                font.weight: Font.Bold
            }}

            Text {{
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.runningTimer
                    ? (root.isBreak ? "Descansando" : "Concentrado")
                    : "Listo"
                color: root.runningTimer ? root.theme.accent : root.theme.textSecondary
                font.family: root.theme.fontUI
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }}
        }}

        Rectangle {{
            width: parent.width
            height: 6
            radius: 3
            color: root.theme.surfaceElevated

            Rectangle {{
                width: Math.round(parent.width * root.progressRatio)
                height: parent.height
                radius: 3
                color: root.theme.accent

                Behavior on width {{
                    NumberAnimation {{
                        duration: 240
                    }}
                }}
            }}
        }}

        Row {{
            width: parent.width
            height: 30
            spacing: 8

            Rectangle {{
                width: Math.round((parent.width - 16) * 0.44)
                height: parent.height
                radius: 9
                color: root.runningTimer ? root.theme.surfaceElevated : root.theme.accent
                border.width: 1
                border.color: root.runningTimer ? root.theme.borderSubtle : root.theme.accent

                Row {{
                    anchors.centerIn: parent
                    spacing: 6

                    NimboGlyph {{
                        name: root.runningTimer ? "pause" : "play"
                        iconSize: 12
                        iconColor: root.runningTimer ? root.theme.textPrimary : root.theme.pureWhite
                        anchors.verticalCenter: parent.verticalCenter
                    }}

                    Text {{
                        text: root.runningTimer ? "Pausar" : "Iniciar"
                        color: root.runningTimer ? root.theme.textPrimary : root.theme.pureWhite
                        font.family: root.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }}
                }}

                MouseArea {{
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleRun()
                }}
            }}

            Rectangle {{
                width: Math.round((parent.width - 16) * 0.28)
                height: parent.height
                radius: 9
                color: root.theme.surfaceElevated
                border.width: 1
                border.color: root.theme.borderSubtle

                Row {{
                    anchors.centerIn: parent
                    spacing: 4

                    NimboGlyph {{
                        name: "refresh"
                        iconSize: 11
                        iconColor: root.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }}

                    Text {{
                        text: "Reset"
                        color: root.theme.textSecondary
                        font.family: root.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }}
                }}

                MouseArea {{
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.resetPhase()
                }}
            }}

            Rectangle {{
                width: Math.max(60, parent.width - 16 - Math.round((parent.width - 16) * 0.44) - Math.round((parent.width - 16) * 0.28))
                height: parent.height
                radius: 9
                color: root.theme.accentSoft
                border.width: 1
                border.color: root.theme.borderSubtle

                Text {{
                    anchors.centerIn: parent
                    text: root.isBreak ? "Enfoque" : "Pausa"
                    color: root.theme.accent
                    font.family: root.theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }}

                MouseArea {{
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setPhase(!root.isBreak)
                }}
            }}
        }}
    }}
}}
"#
    )
}

fn render_pomodoro_bar_pill_qml() -> String {
    format!(
        r#"pragma ComponentBehavior: Bound
import QtQuick

Item {{
    id: root

    required property var theme
    property var pluginMeta: null
    property var pluginHost: null

    property bool runningTimer: false
    property bool isBreak: false
    property int focusSeconds: 25 * 60
    property int breakSeconds: 5 * 60
    property int remainingSeconds: focusSeconds

    implicitWidth: Math.max(92, pillRow.implicitWidth + 18)
    implicitHeight: 30
    width: implicitWidth
    height: implicitHeight

{NIMBO_GLYPH_HELPER_QML}

    function formatMMSS(sec) {{
        const safe = Math.max(0, Math.floor(sec));
        const m = Math.floor(safe / 60);
        const s = safe % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }}

    Timer {{
        id: pillTimer
        interval: 1000
        repeat: true
        running: root.runningTimer && root.visible
        onTriggered: {{
            if (root.remainingSeconds > 1) {{
                root.remainingSeconds -= 1;
            }} else {{
                root.isBreak = !root.isBreak;
                root.remainingSeconds = root.isBreak ? root.breakSeconds : root.focusSeconds;
                root.pingHost("submit", 0.65);
            }}
        }}
    }}

    Rectangle {{
        anchors.fill: parent
        radius: 15
        color: pillMouse.containsMouse
            ? root.theme.surfaceElevated
            : (root.runningTimer ? root.theme.accentSoft : root.theme.surfaceCard)
        border.width: 1
        border.color: root.runningTimer ? root.theme.accent : root.theme.borderSubtle

        Row {{
            id: pillRow
            anchors.centerIn: parent
            spacing: 6

            NimboGlyph {{
                name: "clock"
                iconSize: 12
                iconColor: root.runningTimer ? root.theme.accent : root.theme.textSecondary
                anchors.verticalCenter: parent.verticalCenter
            }}

            Text {{
                anchors.verticalCenter: parent.verticalCenter
                text: root.formatMMSS(root.remainingSeconds)
                color: root.theme.textPrimary
                font.family: root.theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Bold
            }}

            Text {{
                anchors.verticalCenter: parent.verticalCenter
                text: root.isBreak ? "5m" : "25m"
                color: root.runningTimer ? root.theme.accent : root.theme.textSecondary
                font.family: root.theme.fontUI
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }}
        }}

        MouseArea {{
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {{
                if (mouse.button === Qt.RightButton) {{
                    root.runningTimer = false;
                    root.isBreak = !root.isBreak;
                    root.remainingSeconds = root.isBreak ? root.breakSeconds : root.focusSeconds;
                }} else {{
                    root.runningTimer = !root.runningTimer;
                }}
                root.pingHost("tab", 0.50);
            }}
        }}
    }}
}}
"#
    )
}

fn render_world_clock_widget_qml() -> String {
    format!(
        r#"pragma ComponentBehavior: Bound
import QtQuick

Item {{
    id: root

    required property var theme
    property var pluginMeta: null
    property var pluginHost: null

    implicitWidth: 320
    implicitHeight: 176
    width: 320
    height: 176

    property int epochTick: 0
    property int selectedZoneIdx: 0
    readonly property var zones: [
        {{ code: "UTC", city: "Meridiano", offsetMin: 0 }},
        {{ code: "MAD", city: "Madrid", offsetMin: 60 }},
        {{ code: "NYC", city: "Nueva York", offsetMin: -300 }},
        {{ code: "TYO", city: "Tokio", offsetMin: 540 }}
    ]

{NIMBO_GLYPH_HELPER_QML}

    function zoneTimeParts(offsetMinutes, _tick) {{
        const now = new Date();
        const shifted = new Date(now.getTime() + offsetMinutes * 60000);
        const hh = shifted.getUTCHours();
        const mm = shifted.getUTCMinutes();
        const hhStr = (hh < 10 ? "0" : "") + hh;
        const mmStr = (mm < 10 ? "0" : "") + mm;
        const isDay = hh >= 7 && hh < 19;
        return {{ timeStr: hhStr + ":" + mmStr, isDay: isDay }};
    }}

    Timer {{
        id: clockTickTimer
        interval: 15000
        repeat: true
        running: root.visible
        onTriggered: root.epochTick += 1
    }}

    Column {{
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Row {{
            width: parent.width
            height: 24
            spacing: 8

            NimboGlyph {{
                name: "globe"
                iconSize: 15
                iconColor: root.theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }}

            Text {{
                width: parent.width - 118
                text: "RELOJ MUNDIAL"
                color: root.theme.textPrimary
                font.family: root.theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Black
                font.letterSpacing: 0.8
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }}

            Rectangle {{
                width: 84
                height: 22
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: root.theme.accentSoft
                border.width: 1
                border.color: root.theme.accent

                Text {{
                    anchors.centerIn: parent
                    text: root.zones[root.selectedZoneIdx].code + " FOCO"
                    color: root.theme.accent
                    font.family: root.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }}
            }}
        }}

        Grid {{
            width: parent.width
            columns: 2
            columnSpacing: 8
            rowSpacing: 8

            Repeater {{
                model: root.zones
                delegate: Rectangle {{
                    id: zoneCard
                    required property var modelData
                    required property int index
                    readonly property var calc: root.zoneTimeParts(modelData.offsetMin, root.epochTick)
                    readonly property bool isSelected: index === root.selectedZoneIdx

                    width: Math.floor((root.width - 28 - 8) * 0.5)
                    height: 52
                    radius: 12
                    color: isSelected
                        ? root.theme.accentSoft
                        : Qt.rgba(root.theme.surfaceBase.r, root.theme.surfaceBase.g, root.theme.surfaceBase.b, 0.72)
                    border.width: 1
                    border.color: isSelected ? root.theme.accent : root.theme.borderSubtle

                    Row {{
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        NimboGlyph {{
                            name: zoneCard.calc.isDay ? "sun" : "moon"
                            iconSize: 15
                            iconColor: zoneCard.isSelected ? root.theme.accent : root.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }}

                        Column {{
                            width: Math.max(40, parent.width - 24)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {{
                                width: parent.width
                                text: zoneCard.modelData.city
                                color: root.theme.textSecondary
                                font.family: root.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }}

                            Text {{
                                width: parent.width
                                text: zoneCard.calc.timeStr
                                color: root.theme.textPrimary
                                font.family: root.theme.fontMono
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }}
                        }}
                    }}

                    MouseArea {{
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {{
                            root.selectedZoneIdx = zoneCard.index;
                            root.epochTick += 1;
                            root.pingHost("tab", 0.55);
                        }}
                    }}
                }}
            }}
        }}
    }}
}}
"#
    )
}

fn render_world_clock_bar_pill_qml() -> String {
    format!(
        r#"pragma ComponentBehavior: Bound
import QtQuick

Item {{
    id: root

    required property var theme
    property var pluginMeta: null
    property var pluginHost: null

    property int epochTick: 0
    property int zoneIdx: 0
    readonly property var zones: [
        {{ code: "UTC", offsetMin: 0 }},
        {{ code: "MAD", offsetMin: 60 }},
        {{ code: "NYC", offsetMin: -300 }},
        {{ code: "TYO", offsetMin: 540 }}
    ]

    implicitWidth: Math.max(92, pillRow.implicitWidth + 18)
    implicitHeight: 30
    width: implicitWidth
    height: implicitHeight

{NIMBO_GLYPH_HELPER_QML}

    function formattedZone(_tick) {{
        const z = zones[zoneIdx % zones.length];
        const d = new Date(Date.now() + z.offsetMin * 60000);
        const hh = d.getUTCHours();
        const mm = d.getUTCMinutes();
        return z.code + " " + (hh < 10 ? "0" : "") + hh + ":" + (mm < 10 ? "0" : "") + mm;
    }}

    Timer {{
        interval: 15000
        repeat: true
        running: root.visible
        onTriggered: root.epochTick += 1
    }}

    Rectangle {{
        anchors.fill: parent
        radius: 15
        color: pillMouse.containsMouse ? root.theme.surfaceElevated : root.theme.surfaceCard
        border.width: 1
        border.color: pillMouse.containsMouse ? root.theme.accent : root.theme.borderSubtle

        Row {{
            id: pillRow
            anchors.centerIn: parent
            spacing: 6

            NimboGlyph {{
                name: "globe"
                iconSize: 12
                iconColor: root.theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }}

            Text {{
                anchors.verticalCenter: parent.verticalCenter
                text: root.formattedZone(root.epochTick)
                color: root.theme.textPrimary
                font.family: root.theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Bold
            }}
        }}

        MouseArea {{
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {{
                root.zoneIdx = (root.zoneIdx + 1) % root.zones.length;
                root.epochTick += 1;
                root.pingHost("tab", 0.45);
            }}
        }}
    }}
}}
"#
    )
}

fn render_countdown_widget_qml() -> String {
    format!(
        r#"pragma ComponentBehavior: Bound
import QtQuick

Item {{
    id: root

    required property var theme
    property var pluginMeta: null
    property var pluginHost: null

    implicitWidth: 320
    implicitHeight: 176
    width: 320
    height: 176

    property bool runningTimer: false
    property bool finishedAlert: false
    property int totalSeconds: 300
    property int remainingSeconds: 300

    readonly property real progressRatio: totalSeconds > 0
        ? Math.max(0.0, Math.min(1.0, (totalSeconds - remainingSeconds) / totalSeconds))
        : 0.0

{NIMBO_GLYPH_HELPER_QML}

    function formatMMSS(sec) {{
        const safe = Math.max(0, Math.floor(sec));
        const m = Math.floor(safe / 60);
        const s = safe % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }}

    function selectPresetSeconds(secs) {{
        runningTimer = false;
        finishedAlert = false;
        totalSeconds = secs;
        remainingSeconds = secs;
        pingHost("tab", 0.55);
    }}

    function adjustMinutes(deltaMin) {{
        if (runningTimer) return;
        finishedAlert = false;
        const nextSecs = Math.max(60, Math.min(5400, totalSeconds + deltaMin * 60));
        totalSeconds = nextSecs;
        remainingSeconds = nextSecs;
        pingHost("tab", 0.45);
    }}

    Timer {{
        id: countdownTimer
        interval: 1000
        repeat: true
        running: root.runningTimer && root.visible
        onTriggered: {{
            if (root.remainingSeconds > 1) {{
                root.remainingSeconds -= 1;
            }} else {{
                root.remainingSeconds = 0;
                root.runningTimer = false;
                root.finishedAlert = true;
                root.pingHost("submit", 0.95);
            }}
        }}
    }}

    Column {{
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Row {{
            width: parent.width
            height: 24
            spacing: 6

            NimboGlyph {{
                name: "zap"
                iconSize: 14
                iconColor: root.finishedAlert ? root.theme.statusDanger : root.theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }}

            Text {{
                width: Math.max(50, parent.width - 178)
                text: "CUENTA REGRESIVA"
                color: root.theme.textPrimary
                font.family: root.theme.fontMono
                font.pixelSize: 10
                font.weight: Font.Black
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }}

            Repeater {{
                model: [
                    {{ label: "1m", secs: 60 }},
                    {{ label: "5m", secs: 300 }},
                    {{ label: "15m", secs: 900 }},
                    {{ label: "30m", secs: 1800 }}
                ]
                delegate: Rectangle {{
                    id: presetChip
                    required property var modelData
                    readonly property bool selected: root.totalSeconds === modelData.secs

                    width: 34
                    height: 22
                    radius: 11
                    anchors.verticalCenter: parent.verticalCenter
                    color: selected ? root.theme.accent : root.theme.surfaceElevated
                    border.width: 1
                    border.color: selected ? root.theme.accent : root.theme.borderSubtle

                    Text {{
                        anchors.centerIn: parent
                        text: presetChip.modelData.label
                        color: presetChip.selected ? root.theme.pureWhite : root.theme.textSecondary
                        font.family: root.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }}

                    MouseArea {{
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectPresetSeconds(presetChip.modelData.secs)
                    }}
                }}
            }}
        }}

        Item {{
            width: parent.width
            height: 54

            Text {{
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.formatMMSS(root.remainingSeconds)
                color: root.finishedAlert ? root.theme.statusDanger : root.theme.textPrimary
                font.family: root.theme.fontBrand
                font.pixelSize: 38
                font.weight: Font.Bold
            }}

            Row {{
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {{
                    width: 30
                    height: 26
                    radius: 8
                    color: root.theme.surfaceElevated
                    border.width: 1
                    border.color: root.theme.borderSubtle

                    Text {{
                        anchors.centerIn: parent
                        text: "-1m"
                        color: root.theme.textSecondary
                        font.family: root.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }}

                    MouseArea {{
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.adjustMinutes(-1)
                    }}
                }}

                Rectangle {{
                    width: 30
                    height: 26
                    radius: 8
                    color: root.theme.surfaceElevated
                    border.width: 1
                    border.color: root.theme.borderSubtle

                    Text {{
                        anchors.centerIn: parent
                        text: "+1m"
                        color: root.theme.textSecondary
                        font.family: root.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }}

                    MouseArea {{
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.adjustMinutes(1)
                    }}
                }}
            }}
        }}

        Rectangle {{
            width: parent.width
            height: 6
            radius: 3
            color: root.theme.surfaceElevated

            Rectangle {{
                width: Math.round(parent.width * root.progressRatio)
                height: parent.height
                radius: 3
                color: root.finishedAlert ? root.theme.statusDanger : root.theme.accent

                Behavior on width {{
                    NumberAnimation {{
                        duration: 240
                    }}
                }}
            }}
        }}

        Row {{
            width: parent.width
            height: 30
            spacing: 8

            Rectangle {{
                width: Math.round((parent.width - 8) * 0.62)
                height: parent.height
                radius: 9
                color: root.runningTimer ? root.theme.surfaceElevated : root.theme.accent
                border.width: 1
                border.color: root.runningTimer ? root.theme.borderSubtle : root.theme.accent

                Row {{
                    anchors.centerIn: parent
                    spacing: 6

                    NimboGlyph {{
                        name: root.runningTimer ? "pause" : "play"
                        iconSize: 12
                        iconColor: root.runningTimer ? root.theme.textPrimary : root.theme.pureWhite
                        anchors.verticalCenter: parent.verticalCenter
                    }}

                    Text {{
                        text: root.runningTimer
                            ? "Pausar"
                            : (root.finishedAlert ? "Reiniciar" : "Iniciar")
                        color: root.runningTimer ? root.theme.textPrimary : root.theme.pureWhite
                        font.family: root.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }}
                }}

                MouseArea {{
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {{
                        if (root.finishedAlert || root.remainingSeconds === 0) {{
                            root.finishedAlert = false;
                            root.remainingSeconds = root.totalSeconds;
                            root.runningTimer = true;
                        }} else {{
                            root.runningTimer = !root.runningTimer;
                        }}
                        root.pingHost("tab", 0.65);
                    }}
                }}
            }}

            Rectangle {{
                width: Math.max(60, parent.width - 8 - Math.round((parent.width - 8) * 0.62))
                height: parent.height
                radius: 9
                color: root.theme.surfaceElevated
                border.width: 1
                border.color: root.theme.borderSubtle

                Row {{
                    anchors.centerIn: parent
                    spacing: 5

                    NimboGlyph {{
                        name: "refresh"
                        iconSize: 11
                        iconColor: root.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }}

                    Text {{
                        text: "Reset"
                        color: root.theme.textSecondary
                        font.family: root.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }}
                }}

                MouseArea {{
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectPresetSeconds(root.totalSeconds)
                }}
            }}
        }}
    }}
}}
"#
    )
}

fn render_countdown_bar_pill_qml() -> String {
    format!(
        r#"pragma ComponentBehavior: Bound
import QtQuick

Item {{
    id: root

    required property var theme
    property var pluginMeta: null
    property var pluginHost: null

    property bool runningTimer: false
    property int totalSeconds: 300
    property int remainingSeconds: 300

    implicitWidth: Math.max(88, pillRow.implicitWidth + 18)
    implicitHeight: 30
    width: implicitWidth
    height: implicitHeight

{NIMBO_GLYPH_HELPER_QML}

    function formatMMSS(sec) {{
        const safe = Math.max(0, Math.floor(sec));
        const m = Math.floor(safe / 60);
        const s = safe % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }}

    Timer {{
        interval: 1000
        repeat: true
        running: root.runningTimer && root.visible
        onTriggered: {{
            if (root.remainingSeconds > 1) {{
                root.remainingSeconds -= 1;
            }} else {{
                root.remainingSeconds = 0;
                root.runningTimer = false;
                root.pingHost("submit", 0.70);
            }}
        }}
    }}

    Rectangle {{
        anchors.fill: parent
        radius: 15
        color: pillMouse.containsMouse
            ? root.theme.surfaceElevated
            : (root.runningTimer ? root.theme.accentSoft : root.theme.surfaceCard)
        border.width: 1
        border.color: root.remainingSeconds === 0
            ? root.theme.statusDanger
            : (root.runningTimer ? root.theme.accent : root.theme.borderSubtle)

        Row {{
            id: pillRow
            anchors.centerIn: parent
            spacing: 6

            NimboGlyph {{
                name: "zap"
                iconSize: 12
                iconColor: root.remainingSeconds === 0
                    ? root.theme.statusDanger
                    : (root.runningTimer ? root.theme.accent : root.theme.textSecondary)
                anchors.verticalCenter: parent.verticalCenter
            }}

            Text {{
                anchors.verticalCenter: parent.verticalCenter
                text: root.formatMMSS(root.remainingSeconds)
                color: root.theme.textPrimary
                font.family: root.theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Bold
            }}
        }}

        MouseArea {{
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {{
                if (mouse.button === Qt.RightButton) {{
                    root.runningTimer = false;
                    root.remainingSeconds = root.totalSeconds;
                }} else if (root.remainingSeconds === 0) {{
                    root.remainingSeconds = root.totalSeconds;
                    root.runningTimer = true;
                }} else {{
                    root.runningTimer = !root.runningTimer;
                }}
                root.pingHost("tab", 0.45);
            }}
        }}
    }}
}}
"#
    )
}

fn render_habits_widget_qml() -> String {
    format!(
        r#"pragma ComponentBehavior: Bound
import QtQuick

Item {{
    id: root

    required property var theme
    property var pluginMeta: null
    property var pluginHost: null

    implicitWidth: 320
    implicitHeight: 196
    width: 320
    height: 196

    property int completedMask: 0
    readonly property var habitItems: [
        {{ bit: 1, icon: "droplet", label: "Hidratación" }},
        {{ bit: 2, icon: "eye", label: "Pausa Visual" }},
        {{ bit: 4, icon: "activity", label: "Postura" }},
        {{ bit: 8, icon: "zap", label: "Bloque Foco" }}
    ]

    readonly property int completedCount: {{
        let c = 0;
        for (let i = 0; i < habitItems.length; i++) {{
            if ((completedMask & habitItems[i].bit) !== 0) c += 1;
        }}
        return c;
    }}
    readonly property real progressRatio: habitItems.length > 0
        ? completedCount / habitItems.length
        : 0.0

{NIMBO_GLYPH_HELPER_QML}

    function toggleHabit(bit) {{
        completedMask = completedMask ^ bit;
        pingHost("tab", 0.62);
    }}

    function resetAll() {{
        completedMask = 0;
        pingHost("submit", 0.55);
    }}

    Column {{
        anchors.fill: parent
        anchors.margins: 14
        spacing: 9

        Row {{
            width: parent.width
            height: 24
            spacing: 8

            NimboGlyph {{
                name: "check"
                iconSize: 15
                iconColor: root.theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }}

            Text {{
                width: parent.width - 130
                text: "HÁBITOS DIARIOS"
                color: root.theme.textPrimary
                font.family: root.theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Black
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }}

            Rectangle {{
                width: 44
                height: 22
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: root.theme.accentSoft
                border.width: 1
                border.color: root.theme.accent

                Text {{
                    anchors.centerIn: parent
                    text: root.completedCount + "/4"
                    color: root.theme.accent
                    font.family: root.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }}
            }}

            Rectangle {{
                width: 44
                height: 22
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: root.theme.surfaceElevated
                border.width: 1
                border.color: root.theme.borderSubtle

                NimboGlyph {{
                    anchors.centerIn: parent
                    name: "refresh"
                    iconSize: 11
                    iconColor: root.theme.textSecondary
                }}

                MouseArea {{
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.resetAll()
                }}
            }}
        }}

        Rectangle {{
            width: parent.width
            height: 5
            radius: 2.5
            color: root.theme.surfaceElevated

            Rectangle {{
                width: Math.round(parent.width * root.progressRatio)
                height: parent.height
                radius: 2.5
                color: root.theme.accent

                Behavior on width {{
                    NumberAnimation {{
                        duration: 220
                    }}
                }}
            }}
        }}

        Grid {{
            width: parent.width
            columns: 2
            columnSpacing: 8
            rowSpacing: 8

            Repeater {{
                model: root.habitItems
                delegate: Rectangle {{
                    id: habitCard
                    required property var modelData
                    readonly property bool done: (root.completedMask & modelData.bit) !== 0

                    width: Math.floor((root.width - 28 - 8) * 0.5)
                    height: 56
                    radius: 12
                    color: done
                        ? root.theme.accentSoft
                        : Qt.rgba(root.theme.surfaceBase.r, root.theme.surfaceBase.g, root.theme.surfaceBase.b, 0.72)
                    border.width: 1
                    border.color: done ? root.theme.accent : root.theme.borderSubtle

                    Row {{
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        NimboGlyph {{
                            name: habitCard.done ? "check" : habitCard.modelData.icon
                            iconSize: 15
                            iconColor: habitCard.done ? root.theme.accent : root.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }}

                        Column {{
                            width: Math.max(40, parent.width - 24)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {{
                                width: parent.width
                                text: habitCard.modelData.label
                                color: habitCard.done ? root.theme.textPrimary : root.theme.textSecondary
                                font.family: root.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }}

                            Text {{
                                width: parent.width
                                text: habitCard.done ? "Completado" : "Pendiente"
                                color: habitCard.done ? root.theme.accent : root.theme.textMuted
                                font.family: root.theme.fontMono
                                font.pixelSize: 9
                            }}
                        }}
                    }}

                    MouseArea {{
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleHabit(habitCard.modelData.bit)
                    }}
                }}
            }}
        }}
    }}
}}
"#
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn unique_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = env::temp_dir().join(format!(
            "nimbo-plugins-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn test_nimbo_icon_names_synced_with_qml() {
        let qml_path = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
            .join("dots/quickshell/NimboIcon.qml");
        let raw = fs::read_to_string(&qml_path).expect("read NimboIcon.qml");
        let mut qml_icons = BTreeSet::new();
        for line in raw.lines() {
            let trimmed = line.trim();
            if let Some(rest) = trimmed.strip_prefix('"')
                && let Some(end_idx) = rest.find('"')
            {
                let after_quote = rest[end_idx + 1..].trim_start();
                if after_quote.starts_with(':') && after_quote.contains('[') {
                    qml_icons.insert(rest[..end_idx].to_string());
                }
            }
        }
        let rust_icons: BTreeSet<String> = NIMBO_ICON_NAMES.iter().map(|s| (*s).to_string()).collect();
        assert_eq!(qml_icons, rust_icons, "NIMBO_ICON_NAMES desincronizado de NimboIcon.qml");
    }

    #[test]
    fn test_validate_plugin_id_strict() {
        assert!(is_valid_plugin_id("a"));
        assert!(is_valid_plugin_id("pomodoro"));
        assert!(is_valid_plugin_id("world-clock"));
        assert!(is_valid_plugin_id("pomodoro_v2-test"));
        assert!(is_valid_plugin_id("0-alpha_9"));
        assert!(is_valid_plugin_id(&"a".repeat(40)));

        assert!(!is_valid_plugin_id(""));
        assert!(!is_valid_plugin_id(".."));
        assert!(!is_valid_plugin_id("../evil"));
        assert!(!is_valid_plugin_id("/abs/path"));
        assert!(!is_valid_plugin_id("Pomodoro"));
        assert!(!is_valid_plugin_id("-leading-dash"));
        assert!(!is_valid_plugin_id("_leading_under"));
        assert!(!is_valid_plugin_id("has.dot"));
        assert!(!is_valid_plugin_id("has space"));
        assert!(!is_valid_plugin_id(&"a".repeat(41)));
    }

    #[test]
    fn test_reject_path_traversal_entries_and_missing_files() {
        let root = unique_temp_dir("traversal");
        let outside = root.join("evil.qml");
        fs::write(&outside, "import QtQuick\nItem {}\n").unwrap();

        let plugins_dir = root.join("plugins");
        let bad_dir = plugins_dir.join("bad-rel");
        fs::create_dir_all(&bad_dir).unwrap();
        fs::write(
            bad_dir.join("manifest.json"),
            r#"{"id":"bad-rel","type":"widget","entry":"../../evil.qml"}"#,
        )
        .unwrap();

        let bad_abs = plugins_dir.join("bad-abs");
        fs::create_dir_all(&bad_abs).unwrap();
        fs::write(
            bad_abs.join("manifest.json"),
            format!(
                r#"{{"id":"bad-abs","type":"widget","entry":"{}"}}"#,
                outside.display()
            ),
        )
        .unwrap();

        let bad_ext = plugins_dir.join("bad-ext");
        fs::create_dir_all(&bad_ext).unwrap();
        fs::write(bad_ext.join("Widget.txt"), "not qml").unwrap();
        fs::write(
            bad_ext.join("manifest.json"),
            r#"{"id":"bad-ext","type":"widget","entry":"Widget.txt"}"#,
        )
        .unwrap();

        let bad_symlink = plugins_dir.join("bad-symlink");
        fs::create_dir_all(&bad_symlink).unwrap();
        #[cfg(unix)]
        std::os::unix::fs::symlink(&outside, bad_symlink.join("Widget.qml")).unwrap();
        fs::write(
            bad_symlink.join("manifest.json"),
            r#"{"id":"bad-symlink","type":"widget","entry":"Widget.qml"}"#,
        )
        .unwrap();

        let good = plugins_dir.join("good");
        fs::create_dir_all(&good).unwrap();
        fs::write(good.join("Widget.qml"), "import QtQuick\nItem {}\n").unwrap();
        fs::write(good.join("manifest.json"), r#"{"id":"good"}"#).unwrap();

        let report = scan_plugins(&plugins_dir);
        assert_eq!(report.plugins.len(), 1);
        assert_eq!(report.plugins[0].id, "good");

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_manifest_parsing_defaults_and_clamping() {
        let root = unique_temp_dir("defaults");
        let plugins_dir = root.join("plugins");

        let minimal = plugins_dir.join("minimal");
        fs::create_dir_all(&minimal).unwrap();
        fs::write(minimal.join("Widget.qml"), "import QtQuick\nItem {}\n").unwrap();
        fs::write(minimal.join("manifest.json"), r#"{"id":"minimal"}"#).unwrap();

        let clamped = plugins_dir.join("clamped");
        fs::create_dir_all(&clamped).unwrap();
        fs::write(clamped.join("Widget.qml"), "import QtQuick\nItem {}\n").unwrap();
        fs::write(clamped.join("BarPill.qml"), "import QtQuick\nItem {}\n").unwrap();
        fs::write(
            clamped.join("manifest.json"),
            r#"{"id":"clamped","name":"Clamped","type":"both","width":9999,"height":12}"#,
        )
        .unwrap();

        let fallback_type = plugins_dir.join("fallback-type");
        fs::create_dir_all(&fallback_type).unwrap();
        fs::write(fallback_type.join("Widget.qml"), "import QtQuick\nItem {}\n").unwrap();
        fs::write(
            fallback_type.join("manifest.json"),
            r#"{"id":"fallback-type","type":"unknown","width":50,"height":999}"#,
        )
        .unwrap();

        let report = scan_plugins(&plugins_dir);
        assert_eq!(report.plugins.len(), 3);

        let p_min = report.plugins.iter().find(|p| p.id == "minimal").unwrap();
        assert_eq!(p_min.name, "minimal");
        assert_eq!(p_min.version, "0.1.0");
        assert_eq!(p_min.icon, "sparkles");
        assert_eq!(p_min.plugin_type, "widget");
        assert_eq!(p_min.width, 320);
        assert_eq!(p_min.height, 176);

        let p_clamp = report.plugins.iter().find(|p| p.id == "clamped").unwrap();
        assert_eq!(p_clamp.plugin_type, "both");
        assert_eq!(p_clamp.width, 640);
        assert_eq!(p_clamp.height, 80);

        let p_fb = report.plugins.iter().find(|p| p.id == "fallback-type").unwrap();
        assert_eq!(p_fb.plugin_type, "widget");
        assert_eq!(p_fb.width, 160);
        assert_eq!(p_fb.height, 520);

        let parsed = parse_json(&report.to_json()).expect("valid compact json");
        assert_eq!(parsed.get("plugins").and_then(|v| v.as_array()).map(|a| a.len()), Some(3));

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_all_catalog_templates_pass_strict_visual_contract_and_qmllint() {
        let root = unique_temp_dir("catalog-strict");
        let plugins_dir = root.join("plugins");

        for spec in PLUGIN_CATALOG {
            let init = init_plugin_from_template_in(
                &plugins_dir,
                spec.id,
                spec.id,
                true,
                true,
                false,
            )
            .expect("init catalog template ok");

            let report = validate_plugin_dir(&init.plugin_dir, true);
            assert!(
                report.errors.is_empty(),
                "Template '{}' tuvo errores de contrato: {:?}",
                spec.id,
                report.errors
            );
            assert!(
                report.warnings.is_empty(),
                "Template '{}' tuvo warnings de contrato: {:?}",
                spec.id,
                report.warnings
            );
            if find_qt6_qmllint().is_some() {
                assert!(report.qmllint_checked, "Debe haberse ejecutado Qt6 qmllint para '{}'", spec.id);
            }
        }

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_init_idempotency_preserves_user_edits() {
        let root = unique_temp_dir("init");
        let plugins_dir = root.join("plugins");

        let out1 = init_plugin_in(&plugins_dir, "pomodoro", true).expect("init ok");
        assert_eq!(out1.plugin_type, "both");
        assert_eq!(out1.created.len(), 3);
        assert!(out1.preserved.is_empty());

        let widget_path = plugins_dir.join("pomodoro/Widget.qml");
        let manifest_path = plugins_dir.join("pomodoro/manifest.json");
        let custom_widget = "pragma ComponentBehavior: Bound\nimport QtQuick\nItem { property var theme: null; property string custom: \"kept\" }\n";
        let custom_manifest = "{\"id\":\"pomodoro\",\"name\":\"Mi Pomodoro\",\"type\":\"both\"}\n";
        fs::write(&widget_path, custom_widget).unwrap();
        fs::write(&manifest_path, custom_manifest).unwrap();

        let out2 = init_plugin_in(&plugins_dir, "pomodoro", true).expect("re-init ok");
        assert!(out2.created.is_empty());
        assert_eq!(out2.preserved.len(), 3);
        assert_eq!(fs::read_to_string(&widget_path).unwrap(), custom_widget);
        assert_eq!(fs::read_to_string(&manifest_path).unwrap(), custom_manifest);

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_visual_contract_rejects_aesthetic_and_security_violations() {
        let root = unique_temp_dir("violations");
        let bad = root.join("bad-plugin");
        fs::create_dir_all(&bad).unwrap();
        fs::write(
            bad.join("manifest.json"),
            r#"{"id":"bad-plugin","icon":"not-an-icon","type":"widget","entry":"Widget.qml"}"#,
        )
        .unwrap();
        fs::write(
            bad.join("Widget.qml"),
            r##"import QtQuick
import QtQuick.Controls
Item {
    Rectangle {
        anchors.fill: parent
        color: "#FF00AA"
        border.color: "red"
        Rectangle {
            color: Qt.rgba(0.12, 0.14, 0.16, 0.9)
        }
        Text {
            text: "🔥".trimStart()
            font.family: "Comic Sans MS"
        }
        Timer {
            running: true
        }
    }
    function hack() { return eval("1+1"); }
}
"##,
        )
        .unwrap();

        let report = validate_plugin_dir(&bad, false);
        assert!(!report.ok);
        let rules: BTreeSet<&str> = report.errors.iter().map(|e| e.rule).collect();
        for expected in [
            "nimbo-icon-name",
            "no-qtquick-controls",
            "no-duplicate-outer-frame",
            "no-hex-literal",
            "no-named-color-literal",
            "no-hardcoded-rgba",
            "no-emoji-glyph",
            "no-es2019-js",
            "no-hardcoded-font-family",
            "security-forbidden-api",
            "theme-binding-required",
            "theme-tokens-required",
        ] {
            assert!(
                rules.contains(expected),
                "Faltó regla esperada '{expected}' en {rules:?}"
            );
        }
        assert!(report.warnings.iter().any(|w| w.rule == "thermal-timer-visibility"));
        assert!(report.warnings.iter().any(|w| w.rule == "nimbo-icon-contract"));

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_install_local_plugin_blocks_non_compliant_and_allows_compliant() {
        let root = unique_temp_dir("install-local");
        let repo_root = root.join("repo");
        fs::create_dir_all(repo_root.join("dots/nimbo")).unwrap();
        fs::write(
            repo_root.join("dots/nimbo/defaults.conf"),
            "appearance {\n    theme = dark\n}\nwidgets {\n    enabled_plugins = \n}\n",
        )
        .unwrap();

        let plugins_dir = root.join("plugins");
        let bad_src = root.join("bad_src");
        fs::create_dir_all(&bad_src).unwrap();
        fs::write(bad_src.join("manifest.json"), r#"{"id":"rogue","type":"widget"}"#).unwrap();
        fs::write(
            bad_src.join("Widget.qml"),
            "import QtQuick\nItem { property var theme: null; Text { color: \"#ABCDEF\"; text: theme.accent } }\n",
        )
        .unwrap();

        let err = install_plugin_in(
            &repo_root,
            &plugins_dir,
            bad_src.to_str().unwrap(),
            &InstallPluginOpts {
                run_qmllint: false,
                ..Default::default()
            },
        );
        assert!(err.is_err());
        assert!(!plugins_dir.join("rogue").exists());

        // Instalar desde catálogo y verificar enable/disable
        let ok_cat = install_plugin_in(
            &repo_root,
            &plugins_dir,
            "habits",
            &InstallPluginOpts {
                enable: true,
                run_qmllint: false,
                no_reload: true,
                ..Default::default()
            },
        )
        .expect("install catalog ok");
        assert!(ok_cat.enabled);
        assert!(plugins_dir.join("habits/Widget.qml").is_file());

        let list_enabled = read_enabled_plugin_set(&repo_root);
        assert_eq!(list_enabled, vec!["habits".to_string()]);

        let off = set_plugin_enabled_state(&repo_root, &plugins_dir, "habits", false, false)
            .expect("disable ok");
        assert!(!off.enabled);
        assert!(off.enabled_plugins.is_empty());

        // Instalar desde un directorio local conforme cuyo nombre de carpeta difiere del manifest.id
        let local_ok_src = root.join("MyCustomPlugin");
        fs::create_dir_all(&local_ok_src).unwrap();
        fs::write(
            local_ok_src.join("manifest.json"),
            r#"{"id":"custom-local","name":"Custom Local","icon":"sparkles","type":"widget"}"#,
        )
        .unwrap();
        fs::write(
            local_ok_src.join("Widget.qml"),
            r#"pragma ComponentBehavior: Bound
import QtQuick
Item {
    required property var theme
    property string iconUrl: root.theme ? String(root.theme.nimboIconUrl || "") : ""
    id: root
    implicitWidth: 320
    implicitHeight: 176
    Text {
        text: "OK"
        color: root.theme.textPrimary
        font.family: root.theme.fontUI
    }
}
"#,
        )
        .unwrap();

        let local_res = install_plugin_in(
            &repo_root,
            &plugins_dir,
            local_ok_src.to_str().unwrap(),
            &InstallPluginOpts {
                run_qmllint: false,
                no_reload: true,
                ..Default::default()
            },
        )
        .expect("install compliant local plugin ok");
        assert_eq!(local_res.id, "custom-local");
        assert_eq!(local_res.source_kind, "local");
        assert!(plugins_dir.join("custom-local/Widget.qml").is_file());

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_strip_comments_preserves_urls_and_lines() {
        let src = "import QtQuick\n// #FFFFFF comentario\nproperty string u: \"file://#123\"\n/* multi\n#AAAAAA\nline */\nItem {}\n";
        let stripped = strip_qml_comments_preserving_lines(src);
        assert_eq!(src.lines().count(), stripped.lines().count());
        assert!(!stripped.contains("#FFFFFF"));
        assert!(!stripped.contains("#AAAAAA"));
        assert!(stripped.contains("\"file://#123\""));
    }
}
