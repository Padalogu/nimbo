use std::collections::BTreeMap;
use std::fs;
use std::io::Write;
use std::os::unix::fs::{OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
#[cfg(not(test))]
use std::process::Command;

use crate::codec::{JsonValue, json_escape, parse_json};
#[cfg(not(test))]
use crate::linker::expand_home;
use crate::schema::{NIMBO_SCHEMA, SchemaEntry, find_schema_entry, validate_value};

#[derive(Debug, Clone, PartialEq)]
pub struct NimboConfig {
    pub theme: String,           // "light" | "dark"
    pub dynamic_colors: bool,    // true
    pub color_scheme: String,    // "custom" | curated scheme id
    pub accent: String,          // "#F52E3E"
    pub window_radius: u32,      // 28
    pub bar_position: String,    // "bottom" | "top" | "left" | "right"
    pub bar_behavior: String,    // "always" | "autohide"
    pub island_selector: String, // "symbol_name" | "symbol" | "numbers"
    pub open_app_dots: bool,     // true
    pub elevated_bubble: bool,   // true (Burbuja elevada con recorte curvo)
    pub clock_24h: bool,         // true
    pub wallpaper: String,       // "tinta.svg" or we:ID
}

impl Default for NimboConfig {
    fn default() -> Self {
        Self {
            theme: "light".to_string(),
            dynamic_colors: true,
            color_scheme: "custom".to_string(),
            accent: "#F52E3E".to_string(),
            window_radius: 28,
            bar_position: "bottom".to_string(),
            bar_behavior: "always".to_string(),
            island_selector: "symbol_name".to_string(),
            open_app_dots: true,
            elevated_bubble: true,
            clock_24h: true,
            wallpaper: "tinta.svg".to_string(),
        }
    }
}

impl NimboConfig {
    pub fn to_hypr_conf(&self) -> String {
        format!(
            "# =============================================================================\n\
             # NIMBO · Configuración Declarativa del Shell (Sintaxis estilo Hyprland .conf)\n\
             # Sincronizado entre dots/nimbo/defaults.conf y ~/.config/nimbo/nimbo.conf\n\
             # =============================================================================\n\n\
             appearance {{\n\
             \x20   theme = {}\n\
             \x20   dynamic_colors = {}\n\
             \x20   color_scheme = {}\n\
             \x20   accent = {}\n\
             \x20   window_radius = {}\n\
             \x20   wallpaper = {}\n\
             }}\n\n\
             bar {{\n\
             \x20   position = {}\n\
             \x20   behavior = {}\n\
             \x20   island_selector = {}\n\
             \x20   open_app_dots = {}\n\
             \x20   elevated_bubble = {}\n\
             \x20   clock_24h = {}\n\
             }}\n",
            self.theme,
            self.dynamic_colors,
            self.color_scheme,
            self.accent,
            self.window_radius,
            self.wallpaper,
            self.bar_position,
            self.bar_behavior,
            self.island_selector,
            self.open_app_dots,
            self.elevated_bubble,
            self.clock_24h,
        )
    }

    pub fn to_json(&self) -> String {
        format!(
            "{{\"theme\":\"{}\",\"dynamic_colors\":{},\"color_scheme\":\"{}\",\"accent\":\"{}\",\"window_radius\":{},\"wallpaper\":\"{}\",\"position\":\"{}\",\"behavior\":\"{}\",\"island_selector\":\"{}\",\"open_app_dots\":{},\"elevated_bubble\":{},\"clock_24h\":{}}}",
            json_escape(&self.theme),
            self.dynamic_colors,
            json_escape(&self.color_scheme),
            json_escape(&self.accent),
            self.window_radius,
            json_escape(&self.wallpaper),
            json_escape(&self.bar_position),
            json_escape(&self.bar_behavior),
            json_escape(&self.island_selector),
            self.open_app_dots,
            self.elevated_bubble,
            self.clock_24h,
        )
    }
}

#[derive(Debug, Clone)]
pub struct ConfigPaths {
    pub defaults_conf: PathBuf,
    pub user_conf: PathBuf,
    pub session_json: PathBuf,
}

#[cfg(not(test))]
pub(crate) fn config_nimbo_dir() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_CONFIG_HOME")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg).join("nimbo");
    }
    expand_home("~/.config/nimbo")
}

#[cfg(test)]
pub(crate) fn config_nimbo_dir() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_CONFIG_HOME")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg).join("nimbo");
    }
    if let Ok(home) = std::env::var("HOME") {
        return PathBuf::from(home).join(".config/nimbo");
    }
    PathBuf::from(".config/nimbo")
}

pub(crate) fn state_nimbo_dir() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_STATE_HOME")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg).join("nimbo");
    }
    if let Ok(home) = std::env::var("HOME") {
        return PathBuf::from(home).join(".local/state/nimbo");
    }
    PathBuf::from(".local/state/nimbo")
}

impl ConfigPaths {
    #[cfg(not(test))]
    pub fn for_repo(root: &Path) -> Self {
        let defaults_conf = root.join("dots/nimbo/defaults.conf");
        let user_conf = config_nimbo_dir().join("nimbo.conf");
        let session_json = state_nimbo_dir().join("session.json");
        Self {
            defaults_conf,
            user_conf,
            session_json,
        }
    }

    #[cfg(test)]
    pub fn for_repo(root: &Path) -> Self {
        let defaults_conf = root.join("dots/nimbo/defaults.conf");
        let alt_user = root.join("config/nimbo/nimbo.conf");
        let user_conf = if fs::symlink_metadata(&alt_user).is_ok() {
            alt_user
        } else {
            root.join("dots/nimbo/nimbo.conf")
        };
        let session_json = root.join("state/nimbo/session.json");
        Self {
            defaults_conf,
            user_conf,
            session_json,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct KeyOrigin {
    pub section: &'static str,
    pub key: &'static str,
    pub value: String,
    pub source: &'static str, // "built-in" | "defaults.conf" | "nimbo.conf" | "session.json"
}

#[derive(Debug, Clone)]
pub struct ConfigExplanation {
    pub defaults_path: PathBuf,
    pub defaults_present: bool,
    pub user_path: PathBuf,
    pub user_resolved_path: Option<PathBuf>,
    pub user_present: bool,
    pub user_is_symlink: bool,
    pub user_target_writable: bool,
    pub session_path: PathBuf,
    pub session_present: bool,
    pub keys: Vec<KeyOrigin>,
    pub session_entries: BTreeMap<String, JsonValue>,
}

impl ConfigExplanation {
    pub fn to_json(&self) -> String {
        let resolved_json = self
            .user_resolved_path
            .as_ref()
            .map(|p| format!("\"{}\"", json_escape(&p.to_string_lossy())))
            .unwrap_or_else(|| "null".to_string());

        let keys_json = self
            .keys
            .iter()
            .map(|k| {
                format!(
                    "{{\"section\":\"{}\",\"key\":\"{}\",\"value\":\"{}\",\"source\":\"{}\"}}",
                    json_escape(k.section),
                    json_escape(k.key),
                    json_escape(&k.value),
                    json_escape(k.source),
                )
            })
            .collect::<Vec<_>>()
            .join(",");

        let session_obj = JsonValue::Object(self.session_entries.clone()).to_json_string();

        format!(
            "{{\"layers\":{{\"defaults_conf\":{{\"path\":\"{}\",\"present\":{}}},\"nimbo_conf\":{{\"path\":\"{}\",\"resolved_path\":{},\"present\":{},\"is_symlink\":{},\"writable\":{}}},\"session_json\":{{\"path\":\"{}\",\"present\":{}}}}},\"keys\":[{}],\"session\":{}}}",
            json_escape(&self.defaults_path.to_string_lossy()),
            self.defaults_present,
            json_escape(&self.user_path.to_string_lossy()),
            resolved_json,
            self.user_present,
            self.user_is_symlink,
            self.user_target_writable,
            json_escape(&self.session_path.to_string_lossy()),
            self.session_present,
            keys_json,
            session_obj
        )
    }

    pub fn to_human_report(&self) -> String {
        let mut lines = Vec::new();
        lines.push("=== NIMBO 3-LAYER CONFIG EXPLAIN ===".to_string());
        lines.push(format!(
            "  [1] Base (defaults.conf) : {} [{}]",
            self.defaults_path.display(),
            if self.defaults_present {
                "activo"
            } else {
                "ausente -> fallback built-in"
            }
        ));
        let user_detail = if !self.user_present {
            "ausente".to_string()
        } else if self.user_is_symlink {
            let target_disp = self
                .user_resolved_path
                .as_ref()
                .map(|p| p.display().to_string())
                .unwrap_or_else(|| "?".to_string());
            let rw = if self.user_target_writable {
                "escribible"
            } else {
                "solo-lectura (se materializará al guardar)"
            };
            format!("symlink -> {target_disp} ({rw})")
        } else if self.user_target_writable {
            "archivo regular (escribible)".to_string()
        } else {
            "archivo regular (solo-lectura)".to_string()
        };
        lines.push(format!(
            "  [2] Usuario (nimbo.conf) : {} [{}]",
            self.user_path.display(),
            user_detail
        ));
        lines.push(format!(
            "  [3] Sesión (session.json): {} [{}]",
            self.session_path.display(),
            if self.session_present {
                "presente (efímero)"
            } else {
                "ausente"
            }
        ));
        lines.push(String::new());
        lines.push(format!(
            "  {:<24} | {:<22} | {}",
            "CLAVE", "VALOR EFECTIVO", "CAPA ORIGEN"
        ));
        lines.push(format!("  {:-<24}-+-{:-<22}-+-{:-<16}", "", "", ""));
        for k in &self.keys {
            let full_key = format!("{}.{}", k.section, k.key);
            lines.push(format!(
                "  {:<24} | {:<22} | {}",
                full_key, k.value, k.source
            ));
        }
        if !self.session_entries.is_empty() {
            lines.push(String::new());
            lines.push("  Estado efímero (session.json):".to_string());
            for (sk, sv) in &self.session_entries {
                lines.push(format!("    {sk} = {}", sv.display_scalar()));
            }
        }
        lines.join("\n")
    }
}

pub(crate) fn parse_raw_kv_map(raw: &str) -> BTreeMap<String, String> {
    let mut found = BTreeMap::new();
    let mut section = String::new();
    for line in raw.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') || trimmed.starts_with('[') {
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
            let key = k.trim();
            let val = v.trim().trim_matches('"').to_string();
            if section.is_empty() {
                found.insert(key.to_string(), val);
            } else {
                found.insert(format!("{section}.{key}"), val.clone());
                found.entry(key.to_string()).or_insert(val);
            }
        }
    }
    found
}

fn parse_bool_str(val: &str) -> bool {
    matches!(
        val.trim().to_ascii_lowercase().as_str(),
        "true" | "1" | "on" | "yes"
    )
}

fn apply_kv_to_config(cfg: &mut NimboConfig, raw: &str) {
    for line in raw.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty()
            || trimmed.starts_with('#')
            || trimmed.starts_with('[')
            || (trimmed.ends_with('{') && !trimmed.contains('='))
            || trimmed == "}"
        {
            continue;
        }
        if let Some((k, v)) = trimmed.split_once('=') {
            let key = k.trim();
            let val = v.trim().trim_matches('"');
            match key {
                "theme" => cfg.theme = val.to_string(),
                "dynamic_colors" => cfg.dynamic_colors = parse_bool_str(val),
                "color_scheme" => {
                    let norm = val.trim();
                    cfg.color_scheme = if norm.is_empty() {
                        "custom".to_string()
                    } else {
                        norm.to_string()
                    };
                }
                "accent" => cfg.accent = val.to_string(),
                "window_radius" => {
                    if let Ok(n) = val.parse::<u32>() {
                        cfg.window_radius = n;
                    }
                }
                "wallpaper" => cfg.wallpaper = val.to_string(),
                "position" => cfg.bar_position = val.to_string(),
                "behavior" => cfg.bar_behavior = val.to_string(),
                "island_selector" => cfg.island_selector = val.to_string(),
                "open_app_dots" => cfg.open_app_dots = parse_bool_str(val),
                "elevated_bubble" => cfg.elevated_bubble = parse_bool_str(val),
                "clock_24h" => cfg.clock_24h = parse_bool_str(val),
                _ => {}
            }
        }
    }
}

#[cfg(test)]
pub fn parse_nimbo_config(raw: &str) -> NimboConfig {
    let mut cfg = NimboConfig::default();
    apply_kv_to_config(&mut cfg, raw);
    cfg
}

pub fn load_nimbo_config_from_paths(paths: &ConfigPaths) -> NimboConfig {
    let mut cfg = NimboConfig::default();
    if let Ok(def_raw) = fs::read_to_string(&paths.defaults_conf) {
        apply_kv_to_config(&mut cfg, &def_raw);
    }
    if let Ok(user_raw) = fs::read_to_string(&paths.user_conf) {
        apply_kv_to_config(&mut cfg, &user_raw);
    }
    cfg
}

pub fn load_nimbo_config(root: &Path) -> NimboConfig {
    let paths = ConfigPaths::for_repo(root);
    load_nimbo_config_from_paths(&paths)
}

pub fn has_writable_or_present_config(root: &Path) -> bool {
    let paths = ConfigPaths::for_repo(root);
    fs::symlink_metadata(&paths.user_conf).is_ok() || paths.defaults_conf.exists()
}

pub fn explain_nimbo_config_with_paths(paths: &ConfigPaths) -> ConfigExplanation {
    let base = NimboConfig::default();
    let mut origins = vec![
        KeyOrigin {
            section: "appearance",
            key: "theme",
            value: base.theme,
            source: "built-in",
        },
        KeyOrigin {
            section: "appearance",
            key: "dynamic_colors",
            value: base.dynamic_colors.to_string(),
            source: "built-in",
        },
        KeyOrigin {
            section: "appearance",
            key: "color_scheme",
            value: base.color_scheme,
            source: "built-in",
        },
        KeyOrigin {
            section: "appearance",
            key: "accent",
            value: base.accent,
            source: "built-in",
        },
        KeyOrigin {
            section: "appearance",
            key: "window_radius",
            value: base.window_radius.to_string(),
            source: "built-in",
        },
        KeyOrigin {
            section: "appearance",
            key: "wallpaper",
            value: base.wallpaper,
            source: "built-in",
        },
        KeyOrigin {
            section: "bar",
            key: "position",
            value: base.bar_position,
            source: "built-in",
        },
        KeyOrigin {
            section: "bar",
            key: "behavior",
            value: base.bar_behavior,
            source: "built-in",
        },
        KeyOrigin {
            section: "bar",
            key: "island_selector",
            value: base.island_selector,
            source: "built-in",
        },
        KeyOrigin {
            section: "bar",
            key: "open_app_dots",
            value: base.open_app_dots.to_string(),
            source: "built-in",
        },
        KeyOrigin {
            section: "bar",
            key: "elevated_bubble",
            value: base.elevated_bubble.to_string(),
            source: "built-in",
        },
        KeyOrigin {
            section: "bar",
            key: "clock_24h",
            value: base.clock_24h.to_string(),
            source: "built-in",
        },
    ];

    let apply_map_layer =
        |origins: &mut [KeyOrigin], kv: &BTreeMap<String, String>, layer_label: &'static str| {
            for item in origins.iter_mut() {
                let scoped = format!("{}.{}", item.section, item.key);
                if let Some(val) = kv.get(&scoped).or_else(|| kv.get(item.key)) {
                    // Validar tipo numérico/booleano como hace parse_nimbo_config
                    match item.key {
                        "window_radius" => {
                            if let Ok(n) = val.parse::<u32>() {
                                item.value = n.to_string();
                                item.source = layer_label;
                            }
                        }
                        "dynamic_colors" | "open_app_dots" | "elevated_bubble" | "clock_24h" => {
                            item.value = parse_bool_str(val).to_string();
                            item.source = layer_label;
                        }
                        _ => {
                            item.value = val.clone();
                            item.source = layer_label;
                        }
                    }
                }
            }
        };

    let defaults_present = if let Ok(raw) = fs::read_to_string(&paths.defaults_conf) {
        let kv = parse_raw_kv_map(&raw);
        apply_map_layer(&mut origins, &kv, "defaults.conf");
        true
    } else {
        false
    };

    let sym_meta = fs::symlink_metadata(&paths.user_conf).ok();
    let user_present = sym_meta.is_some();
    let user_is_symlink = sym_meta
        .as_ref()
        .is_some_and(|m| m.file_type().is_symlink());
    let user_resolved_path = fs::canonicalize(&paths.user_conf).ok();
    let user_target_writable = user_resolved_path
        .as_deref()
        .is_some_and(|rp| !is_path_readonly_or_nix(rp));

    if let Ok(raw) = fs::read_to_string(&paths.user_conf) {
        let kv = parse_raw_kv_map(&raw);
        apply_map_layer(&mut origins, &kv, "nimbo.conf");
    }

    let mut session_entries = BTreeMap::new();
    let session_present = if let Ok(raw) = fs::read_to_string(&paths.session_json) {
        if let Ok(val) = parse_json(&raw)
            && let Some(obj) = val.as_object()
        {
            session_entries = obj.clone();
            for item in &mut origins {
                let scoped = format!("{}.{}", item.section, item.key);
                if let Some(sv) = obj.get(&scoped).or_else(|| obj.get(item.key)) {
                    item.value = sv.display_scalar();
                    item.source = "session.json";
                }
            }
        }
        true
    } else {
        false
    };

    ConfigExplanation {
        defaults_path: paths.defaults_conf.clone(),
        defaults_present,
        user_path: paths.user_conf.clone(),
        user_resolved_path,
        user_present,
        user_is_symlink,
        user_target_writable,
        session_path: paths.session_json.clone(),
        session_present,
        keys: origins,
        session_entries,
    }
}

pub fn explain_nimbo_config(root: &Path) -> ConfigExplanation {
    let paths = ConfigPaths::for_repo(root);
    explain_nimbo_config_with_paths(&paths)
}

/// Lee si `dynamic_colors` está activo en la configuración resuelta (por defecto `true`).
#[cfg(test)]
pub fn is_dynamic_colors_enabled(root: &Path) -> bool {
    load_nimbo_config(root).dynamic_colors
}

/// Actualiza las secciones `appearance` y `bar` de un `nimbo.conf` existente preservando el resto
/// de secciones y claves intactas. Si el contenido existente está vacío, truncado o carece de las
/// secciones esperadas, aborta con `Err` para evitar pérdida destructiva de claves (B3).
pub fn update_hypr_conf_sections(existing: &str, cfg: &NimboConfig) -> Result<String, String> {
    if existing.trim().is_empty() {
        return Err(
            "nimbo.conf existente está vacío; abortando escritura para evitar pérdida de configuración"
                .to_string(),
        );
    }

    let mut out = Vec::new();
    let mut section = String::new();
    let mut saw_appearance = false;
    let mut saw_bar = false;
    let mut saw_dynamic_colors = false;
    let mut saw_color_scheme = false;

    for line in existing.lines() {
        let trimmed = line.trim();
        if !trimmed.starts_with('#')
            && !trimmed.contains('=')
            && let Some(sec_name) = trimmed.strip_suffix('{')
        {
            let name = sec_name.trim();
            if name == "appearance" {
                saw_appearance = true;
            } else if name == "bar" {
                saw_bar = true;
            }
            section = name.to_string();
            out.push(line.to_string());
            continue;
        }
        if trimmed == "}" {
            if section == "appearance" {
                if !saw_dynamic_colors {
                    out.push(format!("    dynamic_colors = {}", cfg.dynamic_colors));
                    saw_dynamic_colors = true;
                }
                if !saw_color_scheme {
                    out.push(format!("    color_scheme = {}", cfg.color_scheme));
                    saw_color_scheme = true;
                }
            }
            section.clear();
            out.push(line.to_string());
            continue;
        }

        if (section == "appearance" || section == "bar")
            && !trimmed.starts_with('#')
            && let Some((k, _)) = trimmed.split_once('=')
        {
            let key = k.trim();
            match (section.as_str(), key) {
                ("appearance", "theme") => out.push(format!("    theme = {}", cfg.theme)),
                ("appearance", "dynamic_colors") => {
                    out.push(format!("    dynamic_colors = {}", cfg.dynamic_colors));
                    saw_dynamic_colors = true;
                }
                ("appearance", "color_scheme") => {
                    out.push(format!("    color_scheme = {}", cfg.color_scheme));
                    saw_color_scheme = true;
                }
                ("appearance", "accent") => out.push(format!("    accent = {}", cfg.accent)),
                ("appearance", "window_radius") => {
                    out.push(format!("    window_radius = {}", cfg.window_radius))
                }
                ("appearance", "wallpaper") => {
                    out.push(format!("    wallpaper = {}", cfg.wallpaper))
                }
                ("bar", "position") => out.push(format!("    position = {}", cfg.bar_position)),
                ("bar", "behavior") => out.push(format!("    behavior = {}", cfg.bar_behavior)),
                ("bar", "island_selector") => {
                    out.push(format!("    island_selector = {}", cfg.island_selector))
                }
                ("bar", "open_app_dots") => {
                    out.push(format!("    open_app_dots = {}", cfg.open_app_dots))
                }
                ("bar", "elevated_bubble") => {
                    out.push(format!("    elevated_bubble = {}", cfg.elevated_bubble))
                }
                ("bar", "clock_24h") => out.push(format!("    clock_24h = {}", cfg.clock_24h)),
                _ => out.push(line.to_string()),
            }
            continue;
        }

        out.push(line.to_string());
    }

    if !saw_appearance || !saw_bar {
        return Err(
            "nimbo.conf existente carece de secciones obligatorias ('appearance {' / 'bar {'); abortando para no truncar claves"
                .to_string(),
        );
    }
    if !section.is_empty() {
        return Err(format!(
            "nimbo.conf existente está truncado a mitad de la sección '{section}'; abortando escritura"
        ));
    }

    Ok(out.join("\n") + "\n")
}

pub(crate) fn is_path_readonly_or_nix(real_path: &Path) -> bool {
    if real_path.starts_with("/nix/store") {
        return true;
    }
    if let Ok(meta) = fs::metadata(real_path)
        && meta.permissions().readonly()
    {
        return true;
    }
    if let Some(parent) = real_path.parent()
        && let Ok(pmeta) = fs::metadata(parent)
        && pmeta.permissions().readonly()
    {
        return true;
    }
    false
}

fn is_erofs_or_perm_err(e: &std::io::Error) -> bool {
    e.kind() == std::io::ErrorKind::PermissionDenied || e.raw_os_error() == Some(30) // EROFS = 30
}

pub(crate) fn lock_path_for_target(target_path: &Path) -> PathBuf {
    #[cfg(not(test))]
    {
        let _ = target_path;
        state_nimbo_dir().join(".config.lock")
    }
    #[cfg(test)]
    {
        target_path
            .parent()
            .filter(|p| !p.as_os_str().is_empty())
            .unwrap_or_else(|| Path::new("."))
            .join(".nimbo-config.lock")
    }
}

pub(crate) fn acquire_config_lock(lock_path: &Path) -> Result<fs::File, String> {
    if let Some(parent) = lock_path.parent()
        && !parent.as_os_str().is_empty()
    {
        fs::create_dir_all(parent)
            .map_err(|e| format!("Error creando directorio de lock {}: {e}", parent.display()))?;
    }
    let file = fs::OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .mode(0o600)
        .open(lock_path)
        .map_err(|e| format!("Error abriendo lock {}: {e}", lock_path.display()))?;
    file.lock()
        .map_err(|e| format!("Error adquiriendo lock {}: {e}", lock_path.display()))?;
    Ok(file)
}

/// Escribe `bytes` sobre `target_path` de forma atómica preservando symlinks escribibles y
/// materializando un archivo regular `0644` si el symlink apunta a solo lectura (`/nix/store` o `EROFS`).
/// Devuelve `Ok(true)` si materializó un symlink de solo lectura a archivo regular.
pub(crate) fn write_file_erofs_safe(target_path: &Path, bytes: &[u8]) -> Result<bool, String> {
    match fs::symlink_metadata(target_path) {
        Ok(sym_meta) => {
            if !sym_meta.file_type().is_symlink() {
                if let Some(parent) = target_path.parent()
                    && !parent.as_os_str().is_empty()
                {
                    fs::create_dir_all(parent)
                        .map_err(|err| format!("Error creando {}: {err}", parent.display()))?;
                }
                write_atomic_synced(target_path, bytes)?;
                return Ok(false);
            }
            match fs::canonicalize(target_path) {
                Ok(real_path) => {
                    if is_path_readonly_or_nix(&real_path) {
                        write_atomic_synced(target_path, bytes)?;
                        return Ok(true);
                    }
                    match write_atomic_synced_io(&real_path, bytes) {
                        Ok(()) => Ok(false),
                        Err(io_err) if is_erofs_or_perm_err(&io_err) => {
                            write_atomic_synced(target_path, bytes)?;
                            Ok(true)
                        }
                        Err(io_err) => Err(format!(
                            "Error guardando {}: {io_err}",
                            real_path.display()
                        )),
                    }
                }
                Err(_) => {
                    write_atomic_synced(target_path, bytes)?;
                    Ok(true)
                }
            }
        }
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            if let Some(parent) = target_path.parent()
                && !parent.as_os_str().is_empty()
            {
                fs::create_dir_all(parent)
                    .map_err(|err| format!("Error creando {}: {err}", parent.display()))?;
            }
            write_atomic_synced(target_path, bytes)?;
            Ok(false)
        }
        Err(e) => Err(format!(
            "Error inspeccionando {}: {e}",
            target_path.display()
        )),
    }
}

/// Guarda `nimbo.conf` de forma atómica manejando tanto symlinks escribibles de desarrollo como
/// destinos de solo lectura (`/nix/store/...` o `EROFS`):
/// - Si `conf_path` apunta a un destino escribible (`dots/nimbo/nimbo.conf`), escribe sobre `<real_path>`
///   preservando intacto el symlink en `conf_path`.
/// - Si el destino resuelto es de solo lectura (`/nix/store/...`, permisos `0444`, o `EROFS`),
///   materializa atómicamente un archivo regular escribible (`0644`) en `conf_path` sin fallar.
/// - Si `conf_path` aún no existe, siembra desde `defaults_conf` (si existe) para preservar todas las secciones.
pub fn save_nimbo_config_with_defaults(
    conf_path: &Path,
    defaults_conf: Option<&Path>,
    cfg: &NimboConfig,
) -> Result<(), String> {
    let _lock = acquire_config_lock(&lock_path_for_target(conf_path))?;
    match fs::symlink_metadata(conf_path) {
        Ok(_) => {
            let real_path = fs::canonicalize(conf_path).map_err(|e| {
                format!(
                    "Error resolviendo ruta real de {}: {e}",
                    conf_path.display()
                )
            })?;
            let existing = fs::read_to_string(&real_path)
                .map_err(|e| format!("Error leyendo {}: {e}", real_path.display()))?;
            let updated = update_hypr_conf_sections(&existing, cfg)?;
            let _ = write_file_erofs_safe(conf_path, updated.as_bytes())?;
            Ok(())
        }
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            let content = if let Some(def_path) = defaults_conf
                && let Ok(def_raw) = fs::read_to_string(def_path)
                && let Ok(seeded) = update_hypr_conf_sections(&def_raw, cfg)
            {
                seeded
            } else {
                cfg.to_hypr_conf()
            };
            let _ = write_file_erofs_safe(conf_path, content.as_bytes())?;
            Ok(())
        }
        Err(e) => Err(format!(
            "Error inspeccionando {}: {e}",
            conf_path.display()
        )),
    }
}

pub(crate) fn write_atomic_synced_io(
    target_path: &Path,
    bytes: &[u8],
) -> Result<(), std::io::Error> {
    let tmp_path = PathBuf::from(format!(
        "{}.tmp.{}",
        target_path.display(),
        std::process::id()
    ));
    let mut file = fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o644)
        .open(&tmp_path)?;
    // Garantizar 0644 explícito incluso si el archivo temporal preexistía
    let _ = file.set_permissions(fs::Permissions::from_mode(0o644));
    if let Err(e) = file.write_all(bytes).and_then(|()| file.sync_all()) {
        let _ = fs::remove_file(&tmp_path);
        return Err(e);
    }
    drop(file);
    if let Err(e) = fs::rename(&tmp_path, target_path) {
        let _ = fs::remove_file(&tmp_path);
        return Err(e);
    }
    Ok(())
}

pub(crate) fn write_atomic_synced(target_path: &Path, bytes: &[u8]) -> Result<(), String> {
    write_atomic_synced_io(target_path, bytes)
        .map_err(|e| format!("Error escribiendo atómicamente {}: {e}", target_path.display()))
}

#[cfg(test)]
pub fn save_nimbo_config(root: &Path, cfg: &NimboConfig) -> Result<(), String> {
    save_nimbo_config_opts(root, cfg, true)
}

pub fn save_nimbo_config_opts(
    root: &Path,
    cfg: &NimboConfig,
    reload: bool,
) -> Result<(), String> {
    let paths = ConfigPaths::for_repo(root);
    save_nimbo_config_with_defaults(&paths.user_conf, Some(&paths.defaults_conf), cfg)?;

    #[cfg(not(test))]
    if reload {
        notify_quickshell_reload(root);
    }
    #[cfg(test)]
    let _ = reload;

    Ok(())
}

#[derive(Debug, Clone)]
pub struct ResolvedSchemaKey {
    pub entry: &'static SchemaEntry,
    pub value: String,
    pub source: &'static str, // "built-in" | "defaults.conf" | "nimbo.conf" | "session.json"
    pub defaults_val: Option<String>,
    pub user_val: Option<String>,
    pub session_val: Option<String>,
}

impl ResolvedSchemaKey {
    pub fn to_json(&self, explain: bool) -> String {
        let id = self.entry.scoped_id();
        if explain {
            let opt_str = |v: &Option<String>| {
                v.as_ref()
                    .map(|s| format!("\"{}\"", json_escape(s)))
                    .unwrap_or_else(|| "null".to_string())
            };
            format!(
                "{{\"id\":\"{}\",\"section\":\"{}\",\"key\":\"{}\",\"kind\":\"{}\",\"constraints\":{},\"value\":\"{}\",\"default\":\"{}\",\"source\":\"{}\",\"description\":\"{}\",\"layer_values\":{{\"defaults_conf\":{},\"nimbo_conf\":{},\"session_json\":{}}}}}",
                json_escape(&id),
                json_escape(self.entry.section),
                json_escape(self.entry.key),
                json_escape(self.entry.kind.as_str()),
                self.entry.kind.constraints_json(),
                json_escape(&self.value),
                json_escape(self.entry.default),
                json_escape(self.source),
                json_escape(self.entry.description),
                opt_str(&self.defaults_val),
                opt_str(&self.user_val),
                opt_str(&self.session_val),
            )
        } else {
            format!(
                "{{\"id\":\"{}\",\"section\":\"{}\",\"key\":\"{}\",\"kind\":\"{}\",\"value\":\"{}\",\"default\":\"{}\",\"source\":\"{}\",\"description\":\"{}\"}}",
                json_escape(&id),
                json_escape(self.entry.section),
                json_escape(self.entry.key),
                json_escape(self.entry.kind.as_str()),
                json_escape(&self.value),
                json_escape(self.entry.default),
                json_escape(self.source),
                json_escape(self.entry.description),
            )
        }
    }
}

#[derive(Debug, Clone)]
pub struct SchemaConfigReport {
    pub explain_meta: ConfigExplanation,
    pub items: Vec<ResolvedSchemaKey>,
}

impl SchemaConfigReport {
    pub fn layers_json(&self) -> String {
        let m = &self.explain_meta;
        let resolved_json = m
            .user_resolved_path
            .as_ref()
            .map(|p| format!("\"{}\"", json_escape(&p.to_string_lossy())))
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"defaults_conf\":{{\"path\":\"{}\",\"present\":{}}},\"nimbo_conf\":{{\"path\":\"{}\",\"resolved_path\":{},\"present\":{},\"is_symlink\":{},\"writable\":{}}},\"session_json\":{{\"path\":\"{}\",\"present\":{}}}}}",
            json_escape(&m.defaults_path.to_string_lossy()),
            m.defaults_present,
            json_escape(&m.user_path.to_string_lossy()),
            resolved_json,
            m.user_present,
            m.user_is_symlink,
            m.user_target_writable,
            json_escape(&m.session_path.to_string_lossy()),
            m.session_present,
        )
    }

    pub fn to_json(&self, explain: bool) -> String {
        let items_json = self
            .items
            .iter()
            .map(|it| it.to_json(explain))
            .collect::<Vec<_>>()
            .join(",");
        if explain {
            format!(
                "{{\"schema_count\":{},\"layers\":{},\"items\":[{}]}}",
                self.items.len(),
                self.layers_json(),
                items_json
            )
        } else {
            format!(
                "{{\"schema_count\":{},\"items\":[{}]}}",
                self.items.len(),
                items_json
            )
        }
    }
}

pub fn resolve_all_schema_keys_with_paths(paths: &ConfigPaths) -> SchemaConfigReport {
    let explain_meta = explain_nimbo_config_with_paths(paths);
    let def_map = fs::read_to_string(&paths.defaults_conf)
        .map(|s| parse_raw_kv_map(&s))
        .unwrap_or_default();
    let user_map = fs::read_to_string(&paths.user_conf)
        .map(|s| parse_raw_kv_map(&s))
        .unwrap_or_default();

    let mut items = Vec::with_capacity(NIMBO_SCHEMA.len());
    for entry in NIMBO_SCHEMA {
        let scoped = entry.scoped_id();
        let mut val = entry.default.to_string();
        let mut src = "built-in";

        let def_v = def_map
            .get(&scoped)
            .and_then(|v| validate_value(entry, v).ok());
        if let Some(ref dv) = def_v {
            val = dv.clone();
            src = "defaults.conf";
        }

        let usr_v = user_map
            .get(&scoped)
            .and_then(|v| validate_value(entry, v).ok());
        if let Some(ref uv) = usr_v {
            val = uv.clone();
            src = "nimbo.conf";
        }

        let ses_v = explain_meta
            .session_entries
            .get(&scoped)
            .map(JsonValue::display_scalar)
            .and_then(|v| validate_value(entry, &v).ok());
        if let Some(ref sv) = ses_v {
            val = sv.clone();
            src = "session.json";
        }

        items.push(ResolvedSchemaKey {
            entry,
            value: val,
            source: src,
            defaults_val: def_v,
            user_val: usr_v,
            session_val: ses_v,
        });
    }

    SchemaConfigReport {
        explain_meta,
        items,
    }
}

pub fn resolve_all_schema_keys(root: &Path) -> SchemaConfigReport {
    let paths = ConfigPaths::for_repo(root);
    resolve_all_schema_keys_with_paths(&paths)
}

pub fn get_schema_key(
    root: &Path,
    query: &str,
) -> Result<(ConfigExplanation, ResolvedSchemaKey), String> {
    let Some(target_entry) = find_schema_entry(query) else {
        return Err(format!(
            "Clave desconocida en el esquema Nimbo: '{query}'. Usa 'nimbo config list' para inspeccionar las {} claves disponibles.",
            NIMBO_SCHEMA.len()
        ));
    };
    let report = resolve_all_schema_keys(root);
    let found = report
        .items
        .into_iter()
        .find(|it| it.entry.section == target_entry.section && it.entry.key == target_entry.key)
        .ok_or_else(|| format!("Error interno resolviendo '{query}'"))?;
    Ok((report.explain_meta, found))
}

/// Actualiza o inserta una única clave `<key> = <value>` dentro del bloque `<target_section> { ... }`
/// de un archivo `.conf` estilo Hyprland, preservando 100% de comentarios, orden y claves ajenas.
pub fn update_single_key_in_hypr_conf(
    existing: &str,
    target_section: &str,
    target_key: &str,
    new_value: &str,
) -> Result<String, String> {
    if existing.trim().is_empty() {
        return Err(
            "nimbo.conf existente está vacío; abortando escritura para evitar pérdida de configuración"
                .to_string(),
        );
    }

    let mut out = Vec::new();
    let mut cur_section = String::new();
    let mut saw_target_section = false;
    let mut updated_key = false;

    for line in existing.lines() {
        let trimmed = line.trim();
        if !trimmed.starts_with('#')
            && !trimmed.contains('=')
            && let Some(sec_name) = trimmed.strip_suffix('{')
        {
            if !cur_section.is_empty() {
                return Err(format!(
                    "nimbo.conf tiene sección anidada o sin cerrar '{cur_section}'; abortando escritura"
                ));
            }
            let name = sec_name.trim();
            if name == target_section {
                saw_target_section = true;
            }
            cur_section = name.to_string();
            out.push(line.to_string());
            continue;
        }

        if trimmed == "}" {
            if cur_section == target_section && !updated_key {
                out.push(format!("    {target_key} = {new_value}"));
                updated_key = true;
            }
            cur_section.clear();
            out.push(line.to_string());
            continue;
        }

        if cur_section == target_section
            && !trimmed.starts_with('#')
            && let Some((k_raw, _)) = line.split_once('=')
            && k_raw.trim() == target_key
        {
            if !updated_key {
                let indent: String = line.chars().take_while(|c| c.is_whitespace()).collect();
                let prefix_ws = if indent.is_empty() {
                    "    "
                } else {
                    indent.as_str()
                };
                out.push(format!("{prefix_ws}{target_key} = {new_value}"));
                updated_key = true;
            }
            continue;
        }

        out.push(line.to_string());
    }

    if !cur_section.is_empty() {
        return Err(format!(
            "nimbo.conf existente está truncado a mitad de la sección '{cur_section}'; abortando escritura"
        ));
    }

    if !saw_target_section {
        if !out.last().is_some_and(|l| l.trim().is_empty()) {
            out.push(String::new());
        }
        out.push(format!("{target_section} {{"));
        out.push(format!("    {target_key} = {new_value}"));
        out.push("}".to_string());
    }

    Ok(out.join("\n") + "\n")
}

fn save_single_key_to_paths(
    paths: &ConfigPaths,
    section: &str,
    key: &str,
    normalized_val: &str,
) -> Result<(), String> {
    let conf_path = &paths.user_conf;
    let _lock = acquire_config_lock(&lock_path_for_target(conf_path))?;
    match fs::symlink_metadata(conf_path) {
        Ok(_) => {
            let real_path = fs::canonicalize(conf_path).map_err(|e| {
                format!(
                    "Error resolviendo ruta real de {}: {e}",
                    conf_path.display()
                )
            })?;
            let existing = fs::read_to_string(&real_path)
                .map_err(|e| format!("Error leyendo {}: {e}", real_path.display()))?;
            let updated =
                update_single_key_in_hypr_conf(&existing, section, key, normalized_val)?;
            let _ = write_file_erofs_safe(conf_path, updated.as_bytes())?;
            Ok(())
        }
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            let seed = fs::read_to_string(&paths.defaults_conf)
                .unwrap_or_else(|_| NimboConfig::default().to_hypr_conf());
            let updated = update_single_key_in_hypr_conf(&seed, section, key, normalized_val)?;
            let _ = write_file_erofs_safe(conf_path, updated.as_bytes())?;
            Ok(())
        }
        Err(e) => Err(format!(
            "Error inspeccionando {}: {e}",
            conf_path.display()
        )),
    }
}

pub fn set_config_key_opts(
    root: &Path,
    scoped_query: &str,
    raw_value: &str,
    reload: bool,
) -> Result<(&'static SchemaEntry, String), String> {
    let Some(entry) = find_schema_entry(scoped_query) else {
        return Err(format!(
            "Clave desconocida '{scoped_query}'. Usa 'nimbo config list' para ver el esquema declarativo."
        ));
    };
    let normalized = validate_value(entry, raw_value)?;
    let paths = ConfigPaths::for_repo(root);
    save_single_key_to_paths(&paths, entry.section, entry.key, &normalized)?;

    #[cfg(not(test))]
    if reload {
        notify_quickshell_reload(root);
    }
    #[cfg(test)]
    let _ = reload;

    Ok((entry, normalized))
}

pub fn reset_config_key_opts(
    root: &Path,
    scoped_query: &str,
    reload: bool,
) -> Result<(&'static SchemaEntry, String), String> {
    let Some(entry) = find_schema_entry(scoped_query) else {
        return Err(format!(
            "Clave desconocida '{scoped_query}'. Usa 'nimbo config list' para ver el esquema declarativo."
        ));
    };
    let paths = ConfigPaths::for_repo(root);
    let target_default = fs::read_to_string(&paths.defaults_conf)
        .ok()
        .and_then(|raw| {
            let map = parse_raw_kv_map(&raw);
            map.get(&entry.scoped_id()).cloned()
        })
        .and_then(|v| validate_value(entry, &v).ok())
        .unwrap_or_else(|| entry.default.to_string());

    save_single_key_to_paths(&paths, entry.section, entry.key, &target_default)?;

    #[cfg(not(test))]
    if reload {
        notify_quickshell_reload(root);
    }
    #[cfg(test)]
    let _ = reload;

    Ok((entry, target_default))
}

#[cfg(not(test))]
pub fn notify_quickshell_reload(root: &Path) {
    let shell_qml = root.join("dots/quickshell/shell.qml");
    let ok_nimbo = Command::new("quickshell")
        .args(["ipc", "-c", "nimbo", "call", "nimbo", "reloadConfig"])
        .output()
        .map(|o| o.status.success())
        .unwrap_or(false);
    if !ok_nimbo {
        let _ = Command::new("quickshell")
            .args([
                "ipc",
                "-p",
                &shell_qml.to_string_lossy(),
                "call",
                "nimbo",
                "reloadConfig",
            ])
            .output();
    }
}

#[cfg(test)]
pub fn notify_quickshell_reload(_root: &Path) {}

/// Resultado de sincronizar un rol de aplicación predeterminada hacia XDG MIME y Hyprland.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DefaultAppSyncReport {
    pub slot: String,
    pub command: String,
    pub desktop_id: Option<String>,
    pub mime_updated: bool,
    pub hypr_vars_updated: bool,
    pub env_updated: bool,
    pub note: Option<String>,
}

impl DefaultAppSyncReport {
    /// Serializa el reporte de sincronización de aplicaciones a JSON.
    pub fn to_json(&self) -> String {
        let desk_json = match &self.desktop_id {
            Some(d) => format!("\"{}\"", json_escape(d)),
            None => "null".to_string(),
        };
        let note_json = match &self.note {
            Some(n) => format!("\"{}\"", json_escape(n)),
            None => "null".to_string(),
        };
        format!(
            "{{\"slot\":\"{}\",\"command\":\"{}\",\"desktop_id\":{},\"mime_updated\":{},\"hypr_vars_updated\":{},\"env_updated\":{},\"note\":{}}}",
            json_escape(&self.slot),
            json_escape(&self.command),
            desk_json,
            self.mime_updated,
            self.hypr_vars_updated,
            self.env_updated,
            note_json
        )
    }
}

fn normalize_app_slot(slot: &str) -> &str {
    match slot.trim().to_ascii_lowercase().as_str() {
        "navegador" | "browser" => "browser",
        "archivos" | "files" => "files",
        "terminal" => "terminal",
        "codigo" | "código" | "code" => "code",
        _ => "",
    }
}

fn split_shell_words(raw: &str) -> Vec<String> {
    let mut words = Vec::new();
    let mut cur = String::new();
    let mut in_word = false;
    let mut quote: Option<char> = None;
    let mut chars = raw.chars().peekable();
    while let Some(ch) = chars.next() {
        match quote {
            Some('\'') => {
                if ch == '\'' {
                    quote = None;
                } else {
                    cur.push(ch);
                }
                in_word = true;
            }
            Some('"') => {
                if ch == '"' {
                    quote = None;
                } else if ch == '\\'
                    && let Some(&nx) = chars.peek()
                    && (nx == '"' || nx == '\\' || nx == '$')
                {
                    chars.next();
                    cur.push(nx);
                } else {
                    cur.push(ch);
                }
                in_word = true;
            }
            None => {
                if ch == '\'' || ch == '"' {
                    quote = Some(ch);
                    in_word = true;
                } else if ch == '\\'
                    && let Some(nx) = chars.next()
                {
                    cur.push(nx);
                    in_word = true;
                } else if ch.is_whitespace() {
                    if in_word {
                        words.push(std::mem::take(&mut cur));
                        in_word = false;
                    }
                } else {
                    cur.push(ch);
                    in_word = true;
                }
            }
            _ => {}
        }
    }
    if in_word {
        words.push(cur);
    }
    words
}

fn is_desktop_field_code(tok: &str) -> bool {
    if tok == "@@" || tok == "@@u" {
        return true;
    }
    let bytes = tok.as_bytes();
    bytes.len() == 2
        && bytes[0] == b'%'
        && matches!(
            bytes[1],
            b'f' | b'F' | b'u' | b'U' | b'd' | b'D' | b'n' | b'N' | b'i' | b'c' | b'k' | b'v' | b'm'
        )
}

/// Extrae el identificador de binario o app Flatpak desde una línea de comando completa.
pub fn extract_app_cmd_token(raw_cmd: &str) -> String {
    let parts = split_shell_words(raw_cmd.trim());
    let mut idx = 0usize;
    while idx < parts.len() {
        let raw = parts[idx].as_str();
        if is_desktop_field_code(raw) {
            idx += 1;
            continue;
        }
        let is_env_assign = raw.contains('=') && !raw.starts_with('-');
        if is_env_assign {
            idx += 1;
            continue;
        }
        let base = if raw.contains('/') {
            raw.rsplit('/').next().unwrap_or(raw)
        } else {
            raw
        };
        let low = base.to_ascii_lowercase();
        if low.is_empty() {
            idx += 1;
            continue;
        }
        if matches!(
            low.as_str(),
            "env" | "prime-run" | "gamemoderun" | "mangohud" | "nohup" | "setsid" | "exec"
        ) {
            idx += 1;
            continue;
        }
        if low == "flatpak" {
            idx += 1;
            while idx < parts.len() && parts[idx].starts_with('-') {
                idx += 1;
            }
            if idx < parts.len() && parts[idx].eq_ignore_ascii_case("run") {
                idx += 1;
                while idx < parts.len() {
                    let arg = parts[idx].as_str();
                    if arg.is_empty() || is_desktop_field_code(arg) {
                        idx += 1;
                        continue;
                    }
                    if arg == "--" {
                        idx += 1;
                        return parts
                            .get(idx)
                            .map(|s| s.to_ascii_lowercase())
                            .unwrap_or_else(|| "flatpak".to_string());
                    }
                    if arg.starts_with('-') {
                        let takes_val = !arg.contains('=')
                            && matches!(
                                arg.to_ascii_lowercase().as_str(),
                                "--arch"
                                    | "--command"
                                    | "--cwd"
                                    | "--branch"
                                    | "--runtime"
                                    | "--runtime-version"
                                    | "--installation"
                                    | "--commit"
                                    | "--runtime-commit"
                                    | "--parent-pid"
                                    | "--app-path"
                                    | "--usr-path"
                                    | "--share"
                                    | "--unshare"
                                    | "--socket"
                                    | "--nosocket"
                                    | "--device"
                                    | "--nodevice"
                                    | "--filesystem"
                                    | "--nofilesystem"
                                    | "--env"
                                    | "--own-name"
                                    | "--talk-name"
                                    | "--system-own-name"
                                    | "--system-talk-name"
                            );
                        idx += if takes_val && idx + 1 < parts.len() {
                            2
                        } else {
                            1
                        };
                        continue;
                    }
                    return arg.to_ascii_lowercase();
                }
            }
            return "flatpak".to_string();
        }
        if matches!(
            low.as_str(),
            "kitty" | "alacritty" | "foot" | "wezterm" | "sh" | "bash" | "zsh"
        ) && let Some(flag_idx) = (idx + 1..parts.len().saturating_sub(1))
            .find(|&j| parts[j] == "-e" || parts[j] == "-c")
        {
            idx = flag_idx + 1;
            continue;
        }
        return low;
    }
    String::new()
}

#[derive(Debug, Clone)]
struct DesktopEntryMeta {
    id: String,
    exec_raw: String,
    exec_token: String,
    no_display: bool,
    categories: String,
    mime_type: String,
}

fn parse_desktop_entry_meta(path: &Path, id: &str) -> Option<DesktopEntryMeta> {
    let raw = fs::read_to_string(path).ok()?;
    let mut in_main = false;
    let mut exec_raw = String::new();
    let mut no_display = false;
    let mut categories = String::new();
    let mut mime_type = String::new();

    for raw_line in raw.lines() {
        let line = raw_line.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        if line.starts_with('[') && line.ends_with(']') {
            if line == "[Desktop Entry]" {
                in_main = true;
            } else if in_main {
                break;
            }
            continue;
        }
        if !in_main {
            continue;
        }
        let Some((k, v)) = line.split_once('=') else {
            continue;
        };
        let key = k.trim();
        let val = v.trim();
        match key {
            "Exec" => exec_raw = val.to_string(),
            "NoDisplay" => no_display = val.eq_ignore_ascii_case("true"),
            "Categories" => categories = val.to_ascii_lowercase(),
            "MimeType" => mime_type = val.to_ascii_lowercase(),
            _ => {}
        }
    }

    if exec_raw.is_empty() {
        return None;
    }
    let exec_token = extract_app_cmd_token(&exec_raw);
    Some(DesktopEntryMeta {
        id: id.to_string(),
        exec_raw,
        exec_token,
        no_display,
        categories,
        mime_type,
    })
}

fn known_desktop_aliases(tok: &str) -> &'static [&'static str] {
    match tok {
        "vivaldi" | "vivaldi-stable" => &["vivaldi-stable.desktop", "vivaldi.desktop"],
        "brave" | "brave-browser" => &[
            "brave-browser.desktop",
            "brave-origin.desktop",
            "brave.desktop",
        ],
        "chrome" | "google-chrome" => &["google-chrome.desktop", "com.google.Chrome.desktop"],
        "chromium" => &["chromium.desktop", "org.chromium.Chromium.desktop"],
        "zen" | "zen-browser" => &[
            "zen.desktop",
            "zen-browser.desktop",
            "app.zen_browser.zen.desktop",
        ],
        "dolphin" => &["org.kde.dolphin.desktop", "dolphin.desktop"],
        "nautilus" => &["org.gnome.Nautilus.desktop", "nautilus.desktop"],
        "nemo" => &["nemo.desktop"],
        "thunar" => &["thunar.desktop"],
        _ => &[],
    }
}

fn collect_desktop_entries(app_dirs: &[PathBuf]) -> Vec<DesktopEntryMeta> {
    let mut out = Vec::new();
    let mut seen_ids = std::collections::BTreeSet::new();
    for dir in app_dirs {
        let Ok(rd) = fs::read_dir(dir) else {
            continue;
        };
        let mut names: Vec<(String, PathBuf)> = rd
            .flatten()
            .filter_map(|ent| {
                let p = ent.path();
                if p.extension().and_then(|e| e.to_str()) != Some("desktop") {
                    return None;
                }
                let id = p.file_name()?.to_string_lossy().into_owned();
                Some((id, p))
            })
            .collect();
        names.sort_by(|a, b| a.0.cmp(&b.0));
        for (id, path) in names {
            if id.starts_with("userapp-") || !seen_ids.insert(id.clone()) {
                continue;
            }
            if let Some(meta) = parse_desktop_entry_meta(&path, &id) {
                out.push(meta);
            }
        }
    }
    out
}

fn entry_matches_slot_and_token(
    meta: &DesktopEntryMeta,
    slot_norm: &str,
    tok: &str,
    require_role: bool,
) -> bool {
    if meta.no_display || meta.id.starts_with("userapp-") || meta.exec_token != tok {
        return false;
    }
    if meta.exec_raw.contains("--app-id=") || meta.exec_raw.contains("--app=") {
        return false;
    }
    if !require_role {
        return true;
    }
    match slot_norm {
        "browser" => {
            meta.categories.contains("webbrowser") || meta.mime_type.contains("x-scheme-handler/http")
        }
        "files" => meta.categories.contains("filemanager") || meta.mime_type.contains("inode/directory"),
        _ => true,
    }
}

/// Resuelve el archivo `.desktop` real correspondiente a `cmd` en los directorios XDG dados.
pub fn resolve_desktop_id_in_dirs(
    slot: &str,
    cmd: &str,
    desktop_hint: Option<&str>,
    app_dirs: &[PathBuf],
) -> Option<String> {
    let slot_norm = normalize_app_slot(slot);
    let entries = collect_desktop_entries(app_dirs);
    let find_visible = |candidate: &str| -> Option<String> {
        entries
            .iter()
            .find(|m| m.id == candidate && !m.no_display)
            .map(|m| m.id.clone())
    };

    if let Some(hint) = desktop_hint.map(str::trim).filter(|s| !s.is_empty()) {
        let with_ext = if hint.ends_with(".desktop") {
            hint.to_string()
        } else {
            format!("{hint}.desktop")
        };
        if !with_ext.starts_with("userapp-")
            && let Some(found) = find_visible(&with_ext)
        {
            return Some(found);
        }
    }

    let tok = extract_app_cmd_token(cmd);
    if tok.is_empty() {
        return None;
    }

    if !tok.starts_with("userapp-") {
        let direct = format!("{tok}.desktop");
        if let Some(found) = find_visible(&direct) {
            return Some(found);
        }
    }
    for alias in known_desktop_aliases(&tok) {
        if let Some(found) = find_visible(alias) {
            return Some(found);
        }
    }

    if let Some(found) = entries
        .iter()
        .find(|m| entry_matches_slot_and_token(m, slot_norm, &tok, true))
    {
        return Some(found.id.clone());
    }
    entries
        .iter()
        .find(|m| entry_matches_slot_and_token(m, slot_norm, &tok, false))
        .map(|m| m.id.clone())
}

fn hypr_vars_field_for_slot(slot_norm: &str) -> Option<&'static str> {
    match slot_norm {
        "browser" => Some("browser"),
        "files" => Some("fileExplorer"),
        "terminal" => Some("terminal"),
        "code" => Some("editor"),
        _ => None,
    }
}

fn escape_lua_dq(raw: &str) -> String {
    raw.replace('\\', "\\\\").replace('"', "\\\"")
}

/// Actualiza el campo de aplicación en `~/.config/nimbo/hypr-vars.lua` si el archivo existe.
pub fn update_hypr_vars_lua_app(path: &Path, slot: &str, cmd: &str) -> Result<bool, String> {
    let Some(lua_key) = hypr_vars_field_for_slot(normalize_app_slot(slot)) else {
        return Ok(false);
    };
    let clean_cmd = cmd.trim();
    if clean_cmd.is_empty() {
        return Ok(false);
    }
    let existing = match fs::read_to_string(path) {
        Ok(s) => s,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(false),
        Err(e) => return Err(format!("Error leyendo {}: {e}", path.display())),
    };

    let mut changed = false;
    let mut out_lines: Vec<String> = Vec::new();
    let escaped = escape_lua_dq(clean_cmd);

    for line in existing.lines() {
        let trimmed_start = line.trim_start();
        let indent_len = line.len().saturating_sub(trimmed_start.len());
        let indent = &line[..indent_len];
        if let Some(after_key) = trimmed_start.strip_prefix(lua_key)
            && after_key.trim_start().starts_with('=')
        {
            let suffix = if line.trim_end().ends_with(',') { "," } else { "" };
            let replacement = format!("{indent}{lua_key} = \"{escaped}\"{suffix}");
            if replacement != line {
                changed = true;
            }
            out_lines.push(replacement);
            continue;
        }
        out_lines.push(line.to_string());
    }

    if !changed {
        return Ok(false);
    }
    let mut new_content = out_lines.join("\n");
    if existing.ends_with('\n') {
        new_content.push('\n');
    }
    write_atomic_synced(path, new_content.as_bytes())?;
    Ok(true)
}

/// Actualiza `BROWSER=...` en `~/.config/environment.d/10-defaults.conf` si existe y ya define `BROWSER=`.
pub fn update_environment_d_browser(path: &Path, browser_val: &str) -> Result<bool, String> {
    let clean = browser_val.trim();
    if clean.is_empty() {
        return Ok(false);
    }
    let existing = match fs::read_to_string(path) {
        Ok(s) => s,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(false),
        Err(e) => return Err(format!("Error leyendo {}: {e}", path.display())),
    };

    let mut changed = false;
    let mut found_browser = false;
    let mut out_lines: Vec<String> = Vec::new();

    for line in existing.lines() {
        let trimmed = line.trim();
        if trimmed.starts_with("BROWSER=") {
            found_browser = true;
            let replacement = format!("BROWSER={clean}");
            if replacement != line {
                changed = true;
            }
            out_lines.push(replacement);
        } else {
            out_lines.push(line.to_string());
        }
    }

    if !found_browser || !changed {
        return Ok(false);
    }
    let mut new_content = out_lines.join("\n");
    if existing.ends_with('\n') {
        new_content.push('\n');
    }
    write_atomic_synced(path, new_content.as_bytes())?;
    Ok(true)
}

#[cfg(not(test))]
fn default_xdg_app_dirs() -> Vec<PathBuf> {
    let mut dirs = Vec::new();
    let local_apps = match std::env::var_os("XDG_DATA_HOME").filter(|v| !v.is_empty()) {
        Some(v) => PathBuf::from(v).join("applications"),
        None => expand_home("~/.local/share/applications"),
    };
    dirs.push(local_apps);
    dirs.push(PathBuf::from("/usr/local/share/applications"));
    dirs.push(PathBuf::from("/usr/share/applications"));
    dirs.push(expand_home(
        "~/.local/share/flatpak/exports/share/applications",
    ));
    dirs.push(PathBuf::from(
        "/var/lib/flatpak/exports/share/applications",
    ));
    dirs
}

#[cfg(not(test))]
const BROWSER_MIME_TYPES: &[&str] = &[
    "x-scheme-handler/http",
    "x-scheme-handler/https",
    "text/html",
    "application/xhtml+xml",
    "application/xhtml_xml",
    "x-scheme-handler/about",
    "x-scheme-handler/unknown",
    "x-scheme-handler/chrome",
    "application/x-extension-htm",
    "application/x-extension-html",
    "application/x-extension-shtml",
    "application/x-extension-xhtml",
    "application/x-extension-xht",
];

#[cfg(not(test))]
fn apply_xdg_mime_and_gio(desktop_id: &str, mimes: &[&str], set_web_browser: bool) -> bool {
    if set_web_browser {
        let _ = Command::new("xdg-settings")
            .env_remove("BROWSER")
            .args(["set", "default-web-browser", desktop_id])
            .output();
    }
    let mut args = vec!["default", desktop_id];
    args.extend_from_slice(mimes);
    let xdg_ok = Command::new("xdg-mime")
        .args(&args)
        .output()
        .map(|o| o.status.success())
        .unwrap_or(false);

    for mime in mimes.iter().take(3) {
        let _ = Command::new("gio")
            .args(["mime", mime, desktop_id])
            .output();
    }
    xdg_ok
}

/// Sincroniza una aplicación predeterminada hacia `mimeapps.list`, `hypr-vars.lua` y `environment.d`.
#[cfg(not(test))]
pub fn sync_default_app_system(
    slot: &str,
    cmd: &str,
    desktop_hint: Option<&str>,
) -> DefaultAppSyncReport {
    let slot_norm = normalize_app_slot(slot);
    let clean_cmd = cmd.trim();
    if slot_norm.is_empty() || clean_cmd.is_empty() {
        return DefaultAppSyncReport {
            slot: if slot_norm.is_empty() {
                slot.to_string()
            } else {
                slot_norm.to_string()
            },
            command: clean_cmd.to_string(),
            desktop_id: None,
            mime_updated: false,
            hypr_vars_updated: false,
            env_updated: false,
            note: Some("Rol no sincronizable con XDG o comando vacío.".to_string()),
        };
    }

    let app_dirs = default_xdg_app_dirs();
    let desktop_id = if matches!(slot_norm, "browser" | "files") {
        resolve_desktop_id_in_dirs(slot_norm, clean_cmd, desktop_hint, &app_dirs)
    } else {
        None
    };

    let mut mime_updated = false;
    let mut note: Option<String> = None;
    if slot_norm == "browser" {
        if let Some(ref did) = desktop_id {
            mime_updated = apply_xdg_mime_and_gio(did, BROWSER_MIME_TYPES, true);
        } else {
            note = Some(format!(
                "No se encontró .desktop válido para '{}'; solo se actualizaron archivos Nimbo.",
                clean_cmd
            ));
        }
    } else if slot_norm == "files" {
        if let Some(ref did) = desktop_id {
            mime_updated = apply_xdg_mime_and_gio(did, &["inode/directory"], false);
        } else {
            note = Some(format!(
                "No se encontró .desktop válido para '{}'; solo se actualizaron archivos Nimbo.",
                clean_cmd
            ));
        }
    }

    let hypr_vars_path = expand_home("~/.config/nimbo/hypr-vars.lua");
    let hypr_vars_updated = update_hypr_vars_lua_app(&hypr_vars_path, slot_norm, clean_cmd)
        .unwrap_or_else(|e| {
            note = Some(e);
            false
        });

    let mut env_updated = false;
    if slot_norm == "browser" {
        let tok = extract_app_cmd_token(clean_cmd);
        let env_path = expand_home("~/.config/environment.d/10-defaults.conf");
        let browser_env_val = if !tok.is_empty() { tok.as_str() } else { clean_cmd };
        if env_path.is_file() {
            env_updated = update_environment_d_browser(&env_path, browser_env_val).unwrap_or(false);
        }
        let has_env_d_browser = fs::read_to_string(&env_path)
            .map(|s| s.lines().any(|l| l.trim().starts_with("BROWSER=")))
            .unwrap_or(false);
        if has_env_d_browser {
            let _ = Command::new("systemctl")
                .args(["--user", "set-environment", &format!("BROWSER={browser_env_val}")])
                .output();
        } else {
            let _ = Command::new("systemctl")
                .args(["--user", "unset-environment", "BROWSER"])
                .output();
        }
    }

    DefaultAppSyncReport {
        slot: slot_norm.to_string(),
        command: clean_cmd.to_string(),
        desktop_id,
        mime_updated,
        hypr_vars_updated,
        env_updated,
        note,
    }
}

#[cfg(test)]
pub fn sync_default_app_system(
    slot: &str,
    cmd: &str,
    _desktop_hint: Option<&str>,
) -> DefaultAppSyncReport {
    DefaultAppSyncReport {
        slot: normalize_app_slot(slot).to_string(),
        command: cmd.trim().to_string(),
        desktop_id: None,
        mime_updated: false,
        hypr_vars_updated: false,
        env_updated: false,
        note: None,
    }
}

/// Sincroniza todas las aplicaciones configuradas en `apps.*` (`browser`, `files`, `terminal`, `code`).
pub fn sync_all_default_apps_from_config(root: &Path) -> Vec<DefaultAppSyncReport> {
    let mut reports = Vec::new();
    for slot in ["browser", "files", "terminal", "code"] {
        let key = format!("apps.{slot}");
        if let Ok((_, resolved)) = get_schema_key(root, &key)
            && !resolved.value.trim().is_empty()
        {
            reports.push(sync_default_app_system(slot, &resolved.value, None));
        }
    }
    reports
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::symlink;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn make_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = std::env::temp_dir().join(format!(
            "nimbo-theme-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).expect("create temp dir");
        dir
    }

    #[test]
    fn test_roundtrip_nimbo_config() {
        let cfg = NimboConfig {
            theme: "dark".to_string(),
            bar_position: "left".to_string(),
            elevated_bubble: true,
            ..Default::default()
        };
        let hypr = cfg.to_hypr_conf();
        let parsed = parse_nimbo_config(&hypr);
        assert_eq!(parsed, cfg);
    }

    #[test]
    fn test_to_json_escapes_special_chars() {
        let cfg = NimboConfig {
            wallpaper: "wall \"quote\" \\ \n\t".to_string(),
            ..Default::default()
        };
        let json = cfg.to_json();
        assert!(json.contains(r#""wallpaper":"wall \"quote\" \\ \n\t""#));
    }

    #[test]
    fn test_update_hypr_conf_preserves_extra_sections() {
        let sample = "appearance {\n    theme = light\n    dynamic_colors = true\n    accent = #000000\n    window_radius = 20\n    wallpaper = we:4331\n}\n\nbar {\n    position = bottom\n    behavior = always\n    window_dots = 5\n    island_selector = symbol_name\n    open_app_dots = true\n    elevated_bubble = true\n    clock_24h = false\n}\n\nhyprland {\n    layout = dwindle\n    blur_special = false\n}\n";
        let mut cfg = parse_nimbo_config(sample);
        cfg.theme = "dark".to_string();
        cfg.accent = "#DBBE63".to_string();
        let updated = update_hypr_conf_sections(sample, &cfg).expect("valid update");
        assert!(updated.contains("    theme = dark"));
        assert!(updated.contains("    accent = #DBBE63"));
        assert!(updated.contains("    dynamic_colors = true"));
        assert!(updated.contains("    window_dots = 5"));
        assert!(
            updated.contains("hyprland {\n    layout = dwindle\n    blur_special = false\n}")
        );
    }

    #[test]
    fn test_empty_or_truncated_nimbo_conf_aborts_without_wiping() {
        let dir = make_temp_dir("empty-guard");
        let nimbo_dir = dir.join("dots/nimbo");
        fs::create_dir_all(&nimbo_dir).unwrap();
        let conf_path = nimbo_dir.join("nimbo.conf");

        fs::write(&conf_path, "").unwrap();
        let cfg = NimboConfig::default();
        let err = save_nimbo_config(&dir, &cfg).expect_err("must reject empty existing nimbo.conf");
        assert!(err.contains("vacío"));
        assert_eq!(fs::read_to_string(&conf_path).unwrap(), "");

        let partial = "appearance {\n    theme = dark\n}\nhyprland {\n    gaps_in = 10\n";
        fs::write(&conf_path, partial).unwrap();
        let err2 =
            save_nimbo_config(&dir, &cfg).expect_err("must reject truncated existing nimbo.conf");
        assert!(err2.contains("carece") || err2.contains("truncado"));
        assert_eq!(fs::read_to_string(&conf_path).unwrap(), partial);

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_save_nimbo_config_preserves_writable_symlink_and_omits_dead_files() {
        let dir = make_temp_dir("symlink-preserve");
        let real_dir = dir.join("real_repo");
        let link_dir = dir.join("dots/nimbo");
        fs::create_dir_all(&real_dir).unwrap();
        fs::create_dir_all(&link_dir).unwrap();

        let real_conf = real_dir.join("nimbo.conf");
        let initial = "appearance {\n    theme = light\n    dynamic_colors = true\n    accent = #F52E3E\n    window_radius = 20\n    wallpaper = tinta.svg\n}\n\nbar {\n    position = bottom\n    behavior = always\n    island_selector = symbol_name\n    open_app_dots = true\n    elevated_bubble = true\n    clock_24h = true\n}\n\nhyprland {\n    gaps_in = 10\n}\n";
        fs::write(&real_conf, initial).unwrap();

        let symlink_conf = link_dir.join("nimbo.conf");
        symlink(&real_conf, &symlink_conf).unwrap();

        let mut cfg = load_nimbo_config(&dir);
        cfg.theme = "dark".to_string();
        cfg.accent = "#DBBE63".to_string();
        save_nimbo_config(&dir, &cfg).expect("save through symlink ok");

        let meta = fs::symlink_metadata(&symlink_conf).unwrap();
        assert!(meta.file_type().is_symlink());
        assert_eq!(fs::read_link(&symlink_conf).unwrap(), real_conf);

        let updated = fs::read_to_string(&real_conf).unwrap();
        assert!(updated.contains("    theme = dark"));
        assert!(updated.contains("    accent = #DBBE63"));
        assert!(updated.contains("hyprland {\n    gaps_in = 10\n}"));

        assert!(!link_dir.join("barra.toml").exists());
        assert!(!link_dir.join("state.json").exists());

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_readonly_nix_like_symlink_materializes_writable_regular_file() {
        let dir = make_temp_dir("erofs-materialize");
        let ro_store = dir.join("nix_store_sim");
        let user_cfg_dir = dir.join("config/nimbo");
        fs::create_dir_all(&ro_store).unwrap();
        fs::create_dir_all(&user_cfg_dir).unwrap();

        let store_conf = ro_store.join("nimbo.conf");
        let initial = "appearance {\n    theme = light\n    accent = #F52E3E\n    window_radius = 20\n    wallpaper = tinta.svg\n}\n\nbar {\n    position = bottom\n    behavior = always\n    island_selector = symbol_name\n    open_app_dots = true\n    elevated_bubble = true\n    clock_24h = true\n}\n\nhyprland {\n    gaps_in = 10\n}\n";
        fs::write(&store_conf, initial).unwrap();
        // Marcar tanto el archivo como su directorio store en modo solo-lectura (0444 / 0555)
        fs::set_permissions(&store_conf, fs::Permissions::from_mode(0o444)).unwrap();
        fs::set_permissions(&ro_store, fs::Permissions::from_mode(0o555)).unwrap();

        let user_conf = user_cfg_dir.join("nimbo.conf");
        symlink(&store_conf, &user_conf).unwrap();

        let mut cfg = load_nimbo_config(&dir);
        cfg.theme = "dark".to_string();
        cfg.accent = "#44AAFF".to_string();

        let res = save_nimbo_config(&dir, &cfg);

        // Restaurar permisos de directorio para limpieza antes de asserts
        let _ = fs::set_permissions(&ro_store, fs::Permissions::from_mode(0o755));
        let _ = fs::set_permissions(&store_conf, fs::Permissions::from_mode(0o644));

        res.expect("save must succeed by materializing writable regular file");

        let user_meta = fs::symlink_metadata(&user_conf).unwrap();
        assert!(
            !user_meta.file_type().is_symlink(),
            "user_conf should now be a materialized regular file"
        );
        assert!(
            !user_meta.permissions().readonly(),
            "materialized file must be writable"
        );
        let materialized = fs::read_to_string(&user_conf).unwrap();
        assert!(materialized.contains("    theme = dark"));
        assert!(materialized.contains("    accent = #44AAFF"));
        assert!(materialized.contains("hyprland {\n    gaps_in = 10\n}"));
        // El archivo inmutable del store permanece intacto
        assert_eq!(fs::read_to_string(&store_conf).unwrap(), initial);

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_three_layer_resolution_and_explain_sources() {
        let dir = make_temp_dir("three-layer-explain");
        let defaults_conf = dir.join("dots/nimbo/defaults.conf");
        let user_conf = dir.join("config/nimbo/nimbo.conf");
        let session_json = dir.join("state/nimbo/session.json");
        fs::create_dir_all(defaults_conf.parent().unwrap()).unwrap();
        fs::create_dir_all(user_conf.parent().unwrap()).unwrap();
        fs::create_dir_all(session_json.parent().unwrap()).unwrap();

        // Capa 1: defaults.conf define theme, accent, position (deja clock_24h en built-in)
        fs::write(
            &defaults_conf,
            "appearance {\n    theme = dark\n    accent = #F52E3E\n}\nbar {\n    position = top\n}\n",
        )
        .unwrap();

        // Capa 2: nimbo.conf sobreescribe accent
        fs::write(
            &user_conf,
            "appearance {\n    accent = #DBA453\n}\n",
        )
        .unwrap();

        // Capa 3: session.json aporta estado efímero
        fs::write(
            &session_json,
            "{\"dnd\": true, \"waywallen_paused\": false}\n",
        )
        .unwrap();

        let paths = ConfigPaths {
            defaults_conf,
            user_conf,
            session_json,
        };

        let resolved = load_nimbo_config_from_paths(&paths);
        assert_eq!(resolved.theme, "dark");
        assert_eq!(resolved.accent, "#DBA453");
        assert_eq!(resolved.bar_position, "top");
        assert!(resolved.clock_24h);

        let explain = explain_nimbo_config_with_paths(&paths);
        let find_key = |k: &str| explain.keys.iter().find(|o| o.key == k).unwrap();
        assert_eq!(find_key("theme").source, "defaults.conf");
        assert_eq!(find_key("theme").value, "dark");
        assert_eq!(find_key("accent").source, "nimbo.conf");
        assert_eq!(find_key("accent").value, "#DBA453");
        assert_eq!(find_key("position").source, "defaults.conf");
        assert_eq!(find_key("clock_24h").source, "built-in");
        assert_eq!(
            explain
                .session_entries
                .get("dnd")
                .and_then(JsonValue::as_bool),
            Some(true)
        );

        let json_out = explain.to_json();
        let parsed = parse_json(&json_out).expect("explain JSON valid");
        assert!(parsed.get("layers").is_some());
        assert!(parsed.get("keys").and_then(JsonValue::as_array).is_some());

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_schema_set_and_reset_in_place_preserves_comments_and_unknown_keys() {
        let dir = make_temp_dir("schema-set-reset");
        let defaults_conf = dir.join("dots/nimbo/defaults.conf");
        let user_conf = dir.join("config/nimbo/nimbo.conf");
        fs::create_dir_all(defaults_conf.parent().unwrap()).unwrap();
        fs::create_dir_all(user_conf.parent().unwrap()).unwrap();

        fs::write(
            &defaults_conf,
            "appearance {\n    accent = #F52E3E\n    theme = dark\n}\nhyprland {\n    gaps_in = 10\n}\n",
        )
        .unwrap();

        let initial_user = "# Cabecera del usuario\nappearance {\n    # Comentario interno intacto\n    accent = #DBAE63\n    experimental_custom_flag = keep_me\n}\n\nhyprland {\n    gaps_in = 14\n}\n";
        fs::write(&user_conf, initial_user).unwrap();

        let (e1, v1) =
            set_config_key_opts(&dir, "appearance.accent", "#44aaff", false).expect("set accent");
        assert_eq!((e1.section, e1.key), ("appearance", "accent"));
        assert_eq!(v1, "#44AAFF");

        // Clave en sección aún no presente en user_conf -> se añade bloque limpio al final
        let (e2, v2) =
            set_config_key_opts(&dir, "power.profile", "performance", false).expect("set power");
        assert_eq!((e2.section, e2.key), ("power", "profile"));
        assert_eq!(v2, "performance");

        let after_set = fs::read_to_string(&user_conf).unwrap();
        assert!(after_set.contains("# Cabecera del usuario"));
        assert!(after_set.contains("# Comentario interno intacto"));
        assert!(after_set.contains("experimental_custom_flag = keep_me"));
        assert!(after_set.contains("    accent = #44AAFF"));
        assert!(after_set.contains("power {\n    profile = performance\n}"));

        // Reset restaura desde defaults.conf (#F52E3E)
        let (_, reset_val) =
            reset_config_key_opts(&dir, "appearance.accent", false).expect("reset accent");
        assert_eq!(reset_val, "#F52E3E");

        let (_, resolved_acc) = get_schema_key(&dir, "appearance.accent").expect("get accent");
        assert_eq!(resolved_acc.value, "#F52E3E");
        assert_eq!(resolved_acc.source, "nimbo.conf");

        // Validación rechaza valores inválidos sin tocar el archivo
        assert!(set_config_key_opts(&dir, "appearance.accent", "not-a-hex", false).is_err());

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_dynamic_colors_and_color_scheme_roundtrip_and_no_drop() {
        let def = NimboConfig::default();
        assert!(def.dynamic_colors);
        assert_eq!(def.color_scheme, "custom");

        let cfg = NimboConfig {
            theme: "dark".to_string(),
            dynamic_colors: false,
            color_scheme: "catppuccin".to_string(),
            accent: "#CBA6F7".to_string(),
            ..Default::default()
        };
        let hypr = cfg.to_hypr_conf();
        assert!(hypr.contains("dynamic_colors = false"));
        assert!(hypr.contains("color_scheme = catppuccin"));
        assert_eq!(parse_nimbo_config(&hypr), cfg);

        let json_str = cfg.to_json();
        let parsed_json = parse_json(&json_str).expect("valid config json");
        assert_eq!(
            parsed_json.get("dynamic_colors").and_then(JsonValue::as_bool),
            Some(false)
        );
        assert_eq!(
            parsed_json.get("color_scheme").and_then(JsonValue::as_str),
            Some("catppuccin")
        );

        // Si nimbo.conf previo no tenía dynamic_colors/color_scheme, no deben perderse al guardar
        let legacy = "appearance {\n    theme = dark\n    accent = #DBAE63\n    window_radius = 16\n    wallpaper = we:4331\n}\n\nbar {\n    position = bottom\n    behavior = always\n}\n";
        let updated = update_hypr_conf_sections(legacy, &cfg).expect("legacy update ok");
        assert!(updated.contains("    dynamic_colors = false"));
        assert!(updated.contains("    color_scheme = catppuccin"));
        let reparsed = parse_nimbo_config(&updated);
        assert!(!reparsed.dynamic_colors);
        assert_eq!(reparsed.color_scheme, "catppuccin");

        // También probar actualización cuando ya existen las claves
        let dir = make_temp_dir("scheme-persist");
        let nimbo_dir = dir.join("dots/nimbo");
        fs::create_dir_all(&nimbo_dir).unwrap();
        let conf_path = nimbo_dir.join("nimbo.conf");
        fs::write(&conf_path, &updated).unwrap();

        let mut next = load_nimbo_config(&dir);
        assert!(!is_dynamic_colors_enabled(&dir));
        next.dynamic_colors = true;
        next.color_scheme = "nimbo-oro".to_string();
        save_nimbo_config(&dir, &next).expect("save with dynamic_colors & color_scheme");

        let reloaded = load_nimbo_config(&dir);
        assert!(reloaded.dynamic_colors);
        assert!(is_dynamic_colors_enabled(&dir));
        assert_eq!(reloaded.color_scheme, "nimbo-oro");

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_resolve_desktop_id_prefers_real_browser_over_pwa_and_userapp() {
        let dir = make_temp_dir("resolve-browser");
        let local_apps = dir.join("local");
        let sys_apps = dir.join("sys");
        fs::create_dir_all(&local_apps).unwrap();
        fs::create_dir_all(&sys_apps).unwrap();

        fs::write(
            local_apps.join("userapp-Firefox-67DMX3.desktop"),
            "[Desktop Entry]\nType=Application\nNoDisplay=true\nExec=/usr/lib/floorp/floorp %u\n",
        )
        .unwrap();
        fs::write(
            local_apps.join("vivaldi-pwa-Default.desktop"),
            "[Desktop Entry]\nType=Application\nExec=/usr/bin/vivaldi-stable --app-id=abc\nMimeType=text/html;\n",
        )
        .unwrap();
        fs::write(
            local_apps.join("my-custom-vivaldi.desktop"),
            "[Desktop Entry]\nType=Application\nExec=/home/alice/.local/bin/vivaldi-stable %U\nCategories=Network;WebBrowser;\nMimeType=x-scheme-handler/http;x-scheme-handler/https;\n",
        )
        .unwrap();
        fs::write(
            sys_apps.join("vivaldi-stable.desktop"),
            "[Desktop Entry]\nType=Application\nExec=/usr/bin/vivaldi-stable %U\nCategories=Network;WebBrowser;\nMimeType=x-scheme-handler/http;\n",
        )
        .unwrap();

        let app_dirs = vec![local_apps.clone(), sys_apps.clone()];
        assert_eq!(
            resolve_desktop_id_in_dirs(
                "browser",
                "/home/alice/.local/bin/vivaldi-stable",
                None,
                &app_dirs
            ),
            Some("vivaldi-stable.desktop".to_string())
        );

        fs::remove_file(sys_apps.join("vivaldi-stable.desktop")).unwrap();
        assert_eq!(
            resolve_desktop_id_in_dirs(
                "browser",
                "/home/alice/.local/bin/vivaldi-stable",
                Some("userapp-Firefox-67DMX3.desktop"),
                &app_dirs
            ),
            Some("my-custom-vivaldi.desktop".to_string())
        );

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_resolve_desktop_id_resolves_file_manager_over_settings_desktop() {
        let dir = make_temp_dir("resolve-files");
        let sys_apps = dir.join("sys");
        fs::create_dir_all(&sys_apps).unwrap();

        fs::write(
            sys_apps.join("thunar-settings.desktop"),
            "[Desktop Entry]\nType=Application\nExec=thunar-settings\nCategories=Settings;\n",
        )
        .unwrap();
        fs::write(
            sys_apps.join("org.example.ThunarAlt.desktop"),
            "[Desktop Entry]\nType=Application\nExec=thunar %U\nCategories=System;FileManager;\nMimeType=inode/directory;\n",
        )
        .unwrap();
        fs::write(
            sys_apps.join("org.kde.dolphin.desktop"),
            "[Desktop Entry]\nType=Application\nExec=dolphin %u\nCategories=System;FileManager;\n",
        )
        .unwrap();

        let app_dirs = vec![sys_apps];
        assert_eq!(
            resolve_desktop_id_in_dirs("files", "thunar", None, &app_dirs),
            Some("org.example.ThunarAlt.desktop".to_string())
        );
        assert_eq!(
            resolve_desktop_id_in_dirs("archivos", "dolphin", None, &app_dirs),
            Some("org.kde.dolphin.desktop".to_string())
        );

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_update_hypr_vars_lua_and_environment_d_preserve_unrelated_lines() {
        let dir = make_temp_dir("hypr-vars-env");
        let hypr_vars = dir.join("hypr-vars.lua");
        let env_conf = dir.join("10-defaults.conf");

        fs::write(
            &hypr_vars,
            "-- Header\nreturn {\n    terminal = \"kitty\",\n    browser = \"floorp\",\n    editor = \"vim\",\n    fileExplorer = \"thunar\",\n    windowGapsIn = 10,\n}\n",
        )
        .unwrap();
        fs::write(&env_conf, "QT_STYLE=kvantum\nBROWSER=floorp\n").unwrap();

        assert!(update_hypr_vars_lua_app(&hypr_vars, "browser", "/home/u/.local/bin/vivaldi-stable").unwrap());
        let hypr_after = fs::read_to_string(&hypr_vars).unwrap();
        assert!(hypr_after.contains("    browser = \"/home/u/.local/bin/vivaldi-stable\","));
        assert!(hypr_after.contains("    terminal = \"kitty\","));
        assert!(hypr_after.contains("    windowGapsIn = 10,"));
        assert!(!update_hypr_vars_lua_app(&hypr_vars, "browser", "/home/u/.local/bin/vivaldi-stable").unwrap());

        assert!(update_environment_d_browser(&env_conf, "vivaldi-stable").unwrap());
        let env_after = fs::read_to_string(&env_conf).unwrap();
        assert!(env_after.contains("QT_STYLE=kvantum"));
        assert!(env_after.contains("BROWSER=vivaldi-stable"));
        assert!(!update_environment_d_browser(&env_conf, "vivaldi-stable").unwrap());

        let rep = DefaultAppSyncReport {
            slot: "browser".to_string(),
            command: "vivaldi-stable".to_string(),
            desktop_id: Some("vivaldi-stable.desktop".to_string()),
            mime_updated: true,
            hypr_vars_updated: true,
            env_updated: true,
            note: None,
        };
        let parsed = parse_json(&rep.to_json()).expect("valid sync report json");
        assert_eq!(parsed.get("desktop_id").and_then(JsonValue::as_str), Some("vivaldi-stable.desktop"));
        assert_eq!(parsed.get("mime_updated").and_then(JsonValue::as_bool), Some(true));

        let _ = fs::remove_dir_all(&dir);
    }
}
