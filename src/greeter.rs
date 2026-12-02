use std::env;
use std::fs;
use std::io::Write;
use std::os::unix::fs::{OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::Command;

use crate::codec::json_escape;
use crate::system::which_exists;
use crate::theme::{self, NimboConfig};
use crate::wallpaper::{self, WallpaperPalette};

pub const SYSTEM_SDDM_THEMES_DIR: &str = "/usr/share/sddm/themes";
pub const SYSTEM_SDDM_THEME_DIR: &str = "/usr/share/sddm/themes/nimbo";
pub const SDDM_MAIN_CONF: &str = "/etc/sddm.conf";
pub const SDDM_CONF_DROPIN_DIR: &str = "/etc/sddm.conf.d";
pub const SDDM_NIMBO_DROPIN: &str = "/etc/sddm.conf.d/99-nimbo.conf";

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GreeterCliArgs {
    pub sub: String,
    pub dry_run: bool,
}

pub fn parse_greeter_args(sub_args: &[String]) -> Result<GreeterCliArgs, String> {
    let mut dry_run = false;
    let mut pos: Vec<&str> = Vec::new();
    for arg in sub_args {
        match arg.as_str() {
            "--dry-run" => dry_run = true,
            "--help" | "-h" => pos.push("help"),
            other if other.starts_with('-') => {
                return Err(format!("Opción desconocida para greeter: '{other}'"));
            }
            other => pos.push(other),
        }
    }
    let sub = pos.first().copied().unwrap_or("status").to_string();
    Ok(GreeterCliArgs { sub, dry_run })
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GreeterStatusReport {
    pub display_manager: String,
    pub sddm_installed: bool,
    pub sddm_greeter_qt6: bool,
    pub effective_theme: String,
    pub nimbo_installed: bool,
    pub nimbo_active: bool,
    pub system_sync_writable: bool,
    pub repo_theme_dir: PathBuf,
    pub system_theme_dir: PathBuf,
    pub state_greeter_dir: PathBuf,
    pub dropin_path: PathBuf,
    pub synced_scheme: String,
    pub synced_wallpaper: String,
}

impl GreeterStatusReport {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"display_manager\":\"{}\",\"sddm_installed\":{},\"sddm_greeter_qt6\":{},\"effective_theme\":\"{}\",\"nimbo_installed\":{},\"nimbo_active\":{},\"system_sync_writable\":{},\"repo_theme_dir\":\"{}\",\"system_theme_dir\":\"{}\",\"state_greeter_dir\":\"{}\",\"dropin_path\":\"{}\",\"synced_scheme\":\"{}\",\"synced_wallpaper\":\"{}\"}}",
            json_escape(&self.display_manager),
            self.sddm_installed,
            self.sddm_greeter_qt6,
            json_escape(&self.effective_theme),
            self.nimbo_installed,
            self.nimbo_active,
            self.system_sync_writable,
            json_escape(&self.repo_theme_dir.to_string_lossy()),
            json_escape(&self.system_theme_dir.to_string_lossy()),
            json_escape(&self.state_greeter_dir.to_string_lossy()),
            json_escape(&self.dropin_path.to_string_lossy()),
            json_escape(&self.synced_scheme),
            json_escape(&self.synced_wallpaper),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GreeterSyncReport {
    pub scheme_label: String,
    pub is_dark: bool,
    pub accent: String,
    pub wallpaper_source: String,
    pub wallpaper_file: String,
    pub written: Vec<PathBuf>,
    pub system_synced: bool,
}

impl GreeterSyncReport {
    pub fn to_json(&self) -> String {
        let items = self
            .written
            .iter()
            .map(|p| format!("\"{}\"", json_escape(&p.to_string_lossy())))
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"ok\":true,\"scheme_label\":\"{}\",\"is_dark\":{},\"accent\":\"{}\",\"wallpaper_source\":\"{}\",\"wallpaper_file\":\"{}\",\"written\":[{}],\"system_synced\":{}}}",
            json_escape(&self.scheme_label),
            self.is_dark,
            json_escape(&self.accent),
            json_escape(&self.wallpaper_source),
            json_escape(&self.wallpaper_file),
            items,
            self.system_synced,
        )
    }
}

pub fn parse_sddm_theme_from_conf(content: &str) -> Option<String> {
    let mut in_theme = false;
    let mut found: Option<String> = None;
    for raw_line in content.lines() {
        let line = raw_line.trim();
        if line.is_empty() || line.starts_with('#') || line.starts_with(';') {
            continue;
        }
        if line.starts_with('[') && line.ends_with(']') {
            let sec = &line[1..line.len() - 1].trim();
            in_theme = sec.eq_ignore_ascii_case("Theme");
            continue;
        }
        if in_theme && let Some((k, v)) = line.split_once('=') {
            if k.trim().eq_ignore_ascii_case("Current") {
                let val = v.trim();
                if !val.is_empty() {
                    found = Some(val.to_string());
                }
            }
        }
    }
    found
}

pub fn resolve_effective_sddm_theme(main_conf: &Path, dropin_dir: &Path) -> Option<String> {
    let mut current = fs::read_to_string(main_conf)
        .ok()
        .and_then(|s| parse_sddm_theme_from_conf(&s));

    if let Ok(entries) = fs::read_dir(dropin_dir) {
        let mut confs: Vec<PathBuf> = entries
            .flatten()
            .map(|e| e.path())
            .filter(|p| p.extension().and_then(|e| e.to_str()) == Some("conf"))
            .collect();
        confs.sort();
        for path in confs {
            if let Ok(raw) = fs::read_to_string(&path)
                && let Some(val) = parse_sddm_theme_from_conf(&raw)
            {
                current = Some(val);
            }
        }
    }
    current
}

fn escape_qml_string(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for ch in s.chars() {
        match ch {
            '\\' => out.push_str("\\\\"),
            '"' => out.push_str("\\\""),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c => out.push(c),
        }
    }
    out
}

pub fn scheme_display_label(cfg: &NimboConfig) -> String {
    if cfg.dynamic_colors {
        return "Dinámico".to_string();
    }
    if let Some(label) = wallpaper::curated_scheme_label(&cfg.color_scheme) {
        return label.to_string();
    }
    if cfg.color_scheme.eq_ignore_ascii_case("custom") || cfg.color_scheme.trim().is_empty() {
        return "Personalizado".to_string();
    }
    cfg.color_scheme.clone()
}

pub fn render_nimbo_colors_qml(
    palette: &WallpaperPalette,
    cfg: &NimboConfig,
    scheme_label: &str,
    wallpaper_file: &str,
    wallpaper_title: &str,
) -> String {
    let is_dark = palette.is_dark;
    let ramp = if is_dark {
        &palette.dark
    } else {
        &palette.light
    };
    let (txt_pri, txt_sec, txt_mut, status_green) = if is_dark {
        ("#F0F2EE", "#A7AFB2", "#737B7D", "#3FB984")
    } else {
        ("#20262A", "#737B7D", "#A7AFB2", "#146C43")
    };
    let accent = if palette.accent_hex.trim().is_empty() {
        "#F52E3E"
    } else {
        palette.accent_hex.as_str()
    };

    format!(
        "pragma Singleton\n\
         import QtQuick\n\n\
         // Paleta y metadatos sincronizados por `nimbo greeter sync`\n\
         QtObject {{\n\
         \x20   readonly property bool isDark: {is_dark}\n\
         \x20   readonly property color canvasDeep: \"{}\"\n\
         \x20   readonly property color surfaceBase: \"{}\"\n\
         \x20   readonly property color surfaceBar: \"{}\"\n\
         \x20   readonly property color surfaceCard: \"{}\"\n\
         \x20   readonly property color surfaceElevated: \"{}\"\n\
         \x20   readonly property color surfaceMuted: \"{}\"\n\
         \x20   readonly property color borderSubtle: \"{}\"\n\
         \x20   readonly property color accent: \"{}\"\n\
         \x20   readonly property color accentSoft: \"{}\"\n\
         \x20   readonly property color textPrimary: \"{txt_pri}\"\n\
         \x20   readonly property color textSecondary: \"{txt_sec}\"\n\
         \x20   readonly property color textMuted: \"{txt_mut}\"\n\
         \x20   readonly property color statusDanger: \"#F52E3E\"\n\
         \x20   readonly property color statusGreen: \"{status_green}\"\n\
         \x20   readonly property color pureWhite: \"#FFFFFF\"\n\
         \x20   readonly property bool clock24h: {}\n\
         \x20   readonly property string fontBrand: \"Manrope\"\n\
         \x20   readonly property string fontUI: \"Inter\"\n\
         \x20   readonly property string fontMono: \"JetBrains Mono\"\n\
         \x20   readonly property string schemeLabel: \"{}\"\n\
         \x20   readonly property string wallpaperFile: \"{}\"\n\
         \x20   readonly property string wallpaperTitle: \"{}\"\n\
         }}\n",
        escape_qml_string(&ramp.base),
        escape_qml_string(&ramp.base),
        escape_qml_string(&ramp.bar),
        escape_qml_string(&ramp.card),
        escape_qml_string(&ramp.elevated),
        escape_qml_string(&ramp.muted),
        escape_qml_string(&ramp.border),
        escape_qml_string(accent),
        escape_qml_string(&ramp.accent_soft),
        cfg.clock_24h,
        escape_qml_string(scheme_label),
        escape_qml_string(wallpaper_file),
        escape_qml_string(wallpaper_title),
    )
}

fn write_atomic_0644(dest: &Path, bytes: &[u8]) -> Result<(), String> {
    if let Some(parent) = dest.parent()
        && !parent.exists()
    {
        fs::create_dir_all(parent)
            .map_err(|e| format!("Error creando {}: {e}", parent.display()))?;
    }
    let tmp = PathBuf::from(format!("{}.tmp.{}", dest.display(), std::process::id()));
    match fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o644)
        .open(&tmp)
    {
        Ok(mut f) => {
            let _ = f.set_permissions(fs::Permissions::from_mode(0o644));
            if let Err(e) = f.write_all(bytes).and_then(|()| f.sync_all()) {
                let _ = fs::remove_file(&tmp);
                return Err(format!("Error volcando {}: {e}", dest.display()));
            }
            drop(f);
            match fs::rename(&tmp, dest) {
                Ok(()) => Ok(()),
                Err(e) => {
                    let _ = fs::remove_file(&tmp);
                    Err(format!("Error renombrando {}: {e}", dest.display()))
                }
            }
        }
        Err(e) if dest.is_file() && is_file_writable_without_root(dest) => {
            // Directorio padre puede pertenecer a root (/usr/share/sddm/themes/nimbo) con archivo del usuario:
            // escribir in-place con O_TRUNC evita requerir sudo tras instalar.
            let _ = e;
            let mut f = fs::OpenOptions::new()
                .write(true)
                .truncate(true)
                .open(dest)
                .map_err(|err| format!("Error actualizando in-place {}: {err}", dest.display()))?;
            let _ = f.set_permissions(fs::Permissions::from_mode(0o644));
            f.write_all(bytes)
                .and_then(|()| f.sync_all())
                .map_err(|err| format!("Error volcando in-place {}: {err}", dest.display()))
        }
        Err(e) => Err(format!("Error escribiendo {}: {e}", tmp.display())),
    }
}

fn find_existing_writable_wallpaper_name(dir: &Path) -> Option<String> {
    for ext in ["png", "jpg", "jpeg", "webp"] {
        let name = format!("wallpaper.{ext}");
        let p = dir.join(&name);
        if p.is_file() && is_file_writable_without_root(&p) {
            return Some(name);
        }
    }
    None
}

fn normalize_wallpaper_ext(path: &Path) -> &'static str {
    match path
        .extension()
        .and_then(|e| e.to_str())
        .map(|s| s.to_ascii_lowercase())
        .as_deref()
    {
        Some("jpg") | Some("jpeg") => "jpg",
        Some("webp") => "webp",
        _ => "png",
    }
}

fn copy_wallpaper_to_dir(dir: &Path, src: &Path, dest_name: &str) -> Result<PathBuf, String> {
    let bytes = fs::read(src)
        .map_err(|e| format!("Error leyendo wallpaper {}: {e}", src.display()))?;
    let dir_writable = is_dir_writable_without_root(dir);
    let effective_name = if !dir_writable {
        find_existing_writable_wallpaper_name(dir).unwrap_or_else(|| dest_name.to_string())
    } else {
        for ext in ["png", "jpg", "jpeg", "webp"] {
            let old_name = format!("wallpaper.{ext}");
            if old_name != dest_name {
                let old_path = dir.join(&old_name);
                if old_path.exists() {
                    let _ = fs::remove_file(&old_path);
                }
            }
        }
        dest_name.to_string()
    };
    let dest = dir.join(effective_name);
    write_atomic_0644(&dest, &bytes)?;
    Ok(dest)
}

fn is_file_writable_without_root(path: &Path) -> bool {
    if !path.exists() {
        return path
            .parent()
            .is_some_and(is_dir_writable_without_root);
    }
    fs::OpenOptions::new().write(true).open(path).is_ok()
}

fn is_dir_writable_without_root(dir: &Path) -> bool {
    if !dir.is_dir() {
        return false;
    }
    let probe = dir.join(format!(".nimbo-probe-{}", std::process::id()));
    if fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&probe)
        .is_ok()
    {
        let _ = fs::remove_file(&probe);
        true
    } else {
        false
    }
}

pub fn resolve_greeter_wallpaper(repo_root: &Path, cfg: &NimboConfig) -> (Option<PathBuf>, String) {
    let raw = cfg.wallpaper.trim();
    if !raw.is_empty() {
        #[cfg(not(test))]
        {
            let clean = raw.strip_prefix("we:").unwrap_or(raw);
            let catalog = wallpaper::discover_wallpapers(repo_root);
            if let Some(entry) = catalog.iter().find(|w| {
                w.id == raw
                    || w.id.strip_prefix("we:") == Some(clean)
                    || (!w.workshop_id.is_empty() && w.workshop_id == clean)
                    || w.asset_path.to_string_lossy() == raw
                    || w.preview_path.to_string_lossy() == raw
            }) {
                let target = wallpaper::resolve_svg_or_raster_target(&entry.preview_path)
                    .or_else(|| wallpaper::resolve_svg_or_raster_target(&entry.asset_path));
                if let Some(img) = target {
                    return (Some(img), entry.title.clone());
                }
            }
        }

        let candidates = [
            PathBuf::from(raw),
            repo_root.join(raw),
            repo_root.join("dots/wallpapers").join(raw),
        ];
        for cand in candidates {
            if let Some(raster) = wallpaper::resolve_svg_or_raster_target(&cand) {
                let title = cand
                    .file_stem()
                    .and_then(|s| s.to_str())
                    .unwrap_or("Nimbo")
                    .to_string();
                return (Some(raster), title);
            }
        }
    }

    let fallback = repo_root.join("dots/wallpapers/tinta.png");
    if fallback.is_file() {
        return (Some(fallback), "Tinta Carmesí".to_string());
    }
    (None, "Tinta Carmesí".to_string())
}

fn render_theme_conf(wallpaper_file: &str) -> String {
    format!("[General]\nbackground={wallpaper_file}\nInputMethod=\n")
}

fn sync_target_dir(
    dir: &Path,
    palette: &WallpaperPalette,
    cfg: &NimboConfig,
    scheme_label: &str,
    wp_src: Option<&Path>,
    default_wp_filename: &str,
    wp_title: &str,
) -> Result<Vec<PathBuf>, String> {
    let mut out = Vec::new();
    let mut eff_wp_name = default_wp_filename.to_string();
    if let Some(src) = wp_src {
        let wp_dest = copy_wallpaper_to_dir(dir, src, default_wp_filename)?;
        if let Some(name) = wp_dest.file_name().and_then(|s| s.to_str()) {
            eff_wp_name = name.to_string();
        }
        out.push(wp_dest);
    }
    let colors_qml = render_nimbo_colors_qml(palette, cfg, scheme_label, &eff_wp_name, wp_title);
    let colors_path = dir.join("NimboColors.qml");
    write_atomic_0644(&colors_path, colors_qml.as_bytes())?;
    out.push(colors_path);

    let conf_path = dir.join("theme.conf");
    if conf_path.exists() || dir.join("metadata.desktop").exists() {
        write_atomic_0644(&conf_path, render_theme_conf(&eff_wp_name).as_bytes())?;
        out.push(conf_path);
    }
    Ok(out)
}

pub fn sync_greeter_in(
    state_dir: &Path,
    repo_theme_dir: &Path,
    system_theme_dir: &Path,
    palette: &WallpaperPalette,
    cfg: &NimboConfig,
    wp_src: Option<&Path>,
    wp_title: &str,
) -> GreeterSyncReport {
    let scheme_label = scheme_display_label(cfg);
    let wp_filename = wp_src
        .map(|p| format!("wallpaper.{}", normalize_wallpaper_ext(p)))
        .unwrap_or_else(|| "wallpaper.png".to_string());

    let mut written = Vec::new();

    // 1. Siempre sincroniza copia en $XDG_STATE_HOME/nimbo/greeter
    let state_greeter = state_dir.join("greeter");
    if let Ok(files) = sync_target_dir(
        &state_greeter,
        palette,
        cfg,
        &scheme_label,
        wp_src,
        &wp_filename,
        wp_title,
    ) {
        written.extend(files);
    }

    // 2. Sincroniza el tema dentro del repositorio si es escribible
    if repo_theme_dir.is_dir() && is_dir_writable_without_root(repo_theme_dir)
        && let Ok(files) = sync_target_dir(
            repo_theme_dir,
            palette,
            cfg,
            &scheme_label,
            wp_src,
            &wp_filename,
            wp_title,
        )
    {
        written.extend(files);
    }

    // 3. Sincroniza /usr/share/sddm/themes/nimbo si ya está instalado con archivos escribibles por el usuario (sin sudo)
    let mut system_synced = false;
    if system_theme_dir.is_dir()
        && is_file_writable_without_root(&system_theme_dir.join("NimboColors.qml"))
        && let Ok(files) = sync_target_dir(
            system_theme_dir,
            palette,
            cfg,
            &scheme_label,
            wp_src,
            &wp_filename,
            wp_title,
        )
    {
        written.extend(files);
        system_synced = true;
    }

    GreeterSyncReport {
        scheme_label,
        is_dark: palette.is_dark,
        accent: palette.accent_hex.clone(),
        wallpaper_source: wp_src
            .map(|p| p.to_string_lossy().into_owned())
            .unwrap_or_default(),
        wallpaper_file: wp_filename,
        written,
        system_synced,
    }
}

pub fn sync_greeter_with_palette(
    repo_root: &Path,
    palette: &WallpaperPalette,
    cfg: &NimboConfig,
) -> GreeterSyncReport {
    let state_dir = wallpaper::xdg_state_nimbo_dir();
    let repo_theme_dir = repo_root.join("dots/sddm/nimbo");
    let system_theme_dir = Path::new(SYSTEM_SDDM_THEME_DIR);
    let (wp_src, wp_title) = resolve_greeter_wallpaper(repo_root, cfg);
    sync_greeter_in(
        &state_dir,
        &repo_theme_dir,
        system_theme_dir,
        palette,
        cfg,
        wp_src.as_deref(),
        &wp_title,
    )
}

pub fn sync_greeter_for_config(repo_root: &Path) -> GreeterSyncReport {
    let cfg = theme::load_nimbo_config(repo_root);
    let pal = wallpaper::palette_for_config(repo_root);
    sync_greeter_with_palette(repo_root, &pal, &cfg)
}

fn parse_qml_string_prop(content: &str, prop_name: &str) -> Option<String> {
    let needle = format!("property string {prop_name}:");
    for line in content.lines() {
        if let Some(idx) = line.find(&needle) {
            let rest = line[idx + needle.len()..].trim();
            if let Some(stripped) = rest.strip_prefix('"')
                && let Some(end) = stripped.rfind('"')
            {
                return Some(stripped[..end].to_string());
            }
        }
    }
    None
}

fn detect_display_manager() -> String {
    if let Ok(target) = fs::read_link("/etc/systemd/system/display-manager.service")
        && let Some(name) = target.file_name().and_then(|s| s.to_str())
    {
        return name.strip_suffix(".service").unwrap_or(name).to_string();
    }
    "unknown".to_string()
}

pub fn collect_greeter_status(repo_root: &Path) -> GreeterStatusReport {
    let repo_theme_dir = repo_root.join("dots/sddm/nimbo");
    let system_theme_dir = PathBuf::from(SYSTEM_SDDM_THEME_DIR);
    let state_greeter_dir = wallpaper::xdg_state_nimbo_dir().join("greeter");
    let dropin_path = PathBuf::from(SDDM_NIMBO_DROPIN);

    let effective_theme =
        resolve_effective_sddm_theme(Path::new(SDDM_MAIN_CONF), Path::new(SDDM_CONF_DROPIN_DIR))
            .unwrap_or_else(|| "default".to_string());
    let nimbo_installed = system_theme_dir.join("Main.qml").is_file();
    let nimbo_active = effective_theme.eq_ignore_ascii_case("nimbo");
    let system_sync_writable = nimbo_installed
        && is_file_writable_without_root(&system_theme_dir.join("NimboColors.qml"));

    let colors_src = [
        state_greeter_dir.join("NimboColors.qml"),
        repo_theme_dir.join("NimboColors.qml"),
        system_theme_dir.join("NimboColors.qml"),
    ]
    .into_iter()
    .find_map(|p| fs::read_to_string(p).ok())
    .unwrap_or_default();

    let synced_scheme =
        parse_qml_string_prop(&colors_src, "schemeLabel").unwrap_or_else(|| "Nimbo".to_string());
    let synced_wallpaper = parse_qml_string_prop(&colors_src, "wallpaperFile")
        .unwrap_or_else(|| "wallpaper.png".to_string());

    GreeterStatusReport {
        display_manager: detect_display_manager(),
        sddm_installed: which_exists("sddm") || Path::new(SYSTEM_SDDM_THEMES_DIR).is_dir(),
        sddm_greeter_qt6: which_exists("sddm-greeter-qt6"),
        effective_theme,
        nimbo_installed,
        nimbo_active,
        system_sync_writable,
        repo_theme_dir,
        system_theme_dir,
        state_greeter_dir,
        dropin_path,
        synced_scheme,
        synced_wallpaper,
    }
}

pub fn build_install_commands(
    repo_theme_dir: &Path,
    user_name: &str,
    wallpaper_file: &str,
) -> Vec<String> {
    let src = repo_theme_dir.to_string_lossy();
    let sys_dir = SYSTEM_SDDM_THEME_DIR;
    let wp_name = if wallpaper_file.trim().is_empty() {
        "wallpaper.png"
    } else {
        wallpaper_file.trim()
    };
    vec![
        format!("install -d -m 0755 '{sys_dir}'"),
        format!("cp -f '{src}'/*.qml '{src}'/qmldir '{src}'/metadata.desktop '{src}'/theme.conf '{src}'/wallpaper.* '{sys_dir}/' 2>/dev/null || true"),
        format!("chmod 0644 '{sys_dir}'/*.qml '{sys_dir}'/qmldir '{sys_dir}'/metadata.desktop '{sys_dir}'/theme.conf"),
        format!("chmod 0644 '{sys_dir}/{wp_name}' 2>/dev/null || true"),
        format!("chown '{user_name}:{user_name}' '{sys_dir}/NimboColors.qml' '{sys_dir}/theme.conf' '{sys_dir}/{wp_name}'"),
        format!("install -d -m 0755 '{SDDM_CONF_DROPIN_DIR}'"),
        format!("printf '[Theme]\\nCurrent=nimbo\\n\\n[General]\\nInputMethod=\\n' > '{SDDM_NIMBO_DROPIN}' && chmod 0644 '{SDDM_NIMBO_DROPIN}'"),
    ]
}

fn privilege_escalation_tool() -> Option<&'static str> {
    if env::var_os("WAYLAND_DISPLAY").is_some() && which_exists("pkexec") {
        Some("pkexec")
    } else if which_exists("sudo") {
        Some("sudo")
    } else if which_exists("pkexec") {
        Some("pkexec")
    } else {
        None
    }
}

fn run_privileged_script(cmds: &[String], action_label: &str) -> Result<(), String> {
    let Some(esc) = privilege_escalation_tool() else {
        return Err(format!("No se encontró `pkexec` ni `sudo` para {action_label}."));
    };
    let joined = format!("set -e; {}", cmds.join("; "));
    let status = Command::new(esc)
        .args(["sh", "-c", &joined])
        .status()
        .map_err(|e| format!("Error ejecutando '{esc}': {e}"))?;
    if !status.success() {
        return Err(format!(
            "La operación ({action_label}) terminó con código {:?}.",
            status.code()
        ));
    }
    Ok(())
}

pub fn install_greeter_action(repo_root: &Path, dry_run: bool) -> Result<String, String> {
    let sync_rep = sync_greeter_for_config(repo_root);
    let repo_theme_dir = repo_root.join("dots/sddm/nimbo");
    if !repo_theme_dir.join("Main.qml").is_file() {
        return Err(format!(
            "No existe tema SDDM Nimbo en {}",
            repo_theme_dir.display()
        ));
    }
    let user_name = env::var("USER").unwrap_or_else(|_| "root".to_string());
    let cmds = build_install_commands(&repo_theme_dir, &user_name, &sync_rep.wallpaper_file);

    if dry_run {
        return Ok(format!(
            "{} pasos hacia {} ({})",
            cmds.len(),
            SYSTEM_SDDM_THEME_DIR,
            SDDM_NIMBO_DROPIN
        ));
    }

    run_privileged_script(&cmds, "instalar el tema SDDM")?;

    Ok(format!(
        "Nimbo Greeter instalado y activado en {SYSTEM_SDDM_THEME_DIR} (drop-in: {SDDM_NIMBO_DROPIN})."
    ))
}

fn run_greeter_install(repo_root: &Path, dry_run: bool, json: bool) -> Result<(), String> {
    let sync_rep = sync_greeter_for_config(repo_root);
    let repo_theme_dir = repo_root.join("dots/sddm/nimbo");
    if !repo_theme_dir.join("Main.qml").is_file() {
        return Err(format!(
            "No existe tema SDDM Nimbo en {}",
            repo_theme_dir.display()
        ));
    }
    let user_name = env::var("USER").unwrap_or_else(|_| "root".to_string());
    let cmds = build_install_commands(&repo_theme_dir, &user_name, &sync_rep.wallpaper_file);

    if dry_run {
        if json {
            let cmds_json = cmds
                .iter()
                .map(|c| format!("\"{}\"", json_escape(c)))
                .collect::<Vec<_>>()
                .join(",");
            println!(
                "{{\"ok\":true,\"dry_run\":true,\"target_dir\":\"{}\",\"dropin\":\"{}\",\"commands\":[{}]}}",
                json_escape(SYSTEM_SDDM_THEME_DIR),
                json_escape(SDDM_NIMBO_DROPIN),
                cmds_json
            );
        } else {
            println!(
                "[DRY-RUN] Plan de instalación de Nimbo Greeter en {SYSTEM_SDDM_THEME_DIR}:"
            );
            for cmd in &cmds {
                println!("  {cmd}");
            }
        }
        return Ok(());
    }

    run_privileged_script(&cmds, "instalar el tema SDDM")?;

    if json {
        let st = collect_greeter_status(repo_root);
        println!("{}", st.to_json());
    } else {
        println!(
            "Nimbo Greeter instalado y activado en {SYSTEM_SDDM_THEME_DIR} (drop-in: {SDDM_NIMBO_DROPIN})."
        );
    }
    Ok(())
}

fn run_greeter_uninstall(repo_root: &Path, dry_run: bool, json: bool) -> Result<(), String> {
    let cmds = [
        format!("rm -f '{SDDM_NIMBO_DROPIN}'"),
        format!("rm -rf '{SYSTEM_SDDM_THEME_DIR}'"),
    ];
    if dry_run {
        if json {
            let cmds_json = cmds
                .iter()
                .map(|c| format!("\"{}\"", json_escape(c)))
                .collect::<Vec<_>>()
                .join(",");
            println!(
                "{{\"ok\":true,\"dry_run\":true,\"commands\":[{cmds_json}]}}"
            );
        } else {
            println!("[DRY-RUN] Plan de desinstalación de Nimbo Greeter:");
            for cmd in &cmds {
                println!("  {cmd}");
            }
        }
        return Ok(());
    }

    let Some(esc) = privilege_escalation_tool() else {
        return Err("No se encontró `pkexec` ni `sudo` para desinstalar el tema SDDM.".to_string());
    };
    let joined = format!("set -e; {}", cmds.join("; "));
    let status = Command::new(esc)
        .args(["sh", "-c", &joined])
        .status()
        .map_err(|e| format!("Error ejecutando '{esc}': {e}"))?;
    if !status.success() {
        return Err(format!(
            "La desinstalación de SDDM terminó con código {:?}.",
            status.code()
        ));
    }
    if json {
        println!("{}", collect_greeter_status(repo_root).to_json());
    } else {
        println!("Nimbo Greeter desinstalado de SDDM.");
    }
    Ok(())
}

fn run_greeter_preview(repo_root: &Path, json: bool) -> Result<(), String> {
    if !which_exists("sddm-greeter-qt6") {
        return Err("`sddm-greeter-qt6` no está instalado en el sistema.".to_string());
    }
    let sync_rep = sync_greeter_for_config(repo_root);
    let repo_theme = repo_root.join("dots/sddm/nimbo");
    let theme_dir = if repo_theme.join("Main.qml").is_file() {
        repo_theme
    } else {
        PathBuf::from(SYSTEM_SDDM_THEME_DIR)
    };
    if !theme_dir.join("Main.qml").is_file() {
        return Err(format!(
            "No se encontró Main.qml del greeter en {}",
            theme_dir.display()
        ));
    }

    let child = Command::new("sddm-greeter-qt6")
        .args(["--test-mode", "--theme", &theme_dir.to_string_lossy()])
        .spawn()
        .map_err(|e| format!("Error lanzando sddm-greeter-qt6: {e}"))?;
    let pid = child.id();

    if json {
        println!(
            "{{\"ok\":true,\"pid\":{},\"theme_dir\":\"{}\",\"scheme_label\":\"{}\",\"wallpaper_file\":\"{}\"}}",
            pid,
            json_escape(&theme_dir.to_string_lossy()),
            json_escape(&sync_rep.scheme_label),
            json_escape(&sync_rep.wallpaper_file),
        );
    } else {
        println!(
            "Vista previa de Nimbo Greeter lanzada (PID {pid}) con tema {}",
            theme_dir.display()
        );
    }
    Ok(())
}

fn print_greeter_help() {
    println!("Uso: nimbo greeter <status|sync|preview|install|uninstall> [--dry-run] [--json]");
    println!("Subcomandos:");
    println!("  status                 Inspecciona el display manager, tema SDDM activo y estado de sincronización");
    println!("  sync                   Sincroniza NimboColors.qml y wallpaper actual sin requerir sudo");
    println!("  preview                Sincroniza y abre vista previa en vivo (`sddm-greeter-qt6 --test-mode`)");
    println!("  install [--dry-run]    Instala el tema en /usr/share/sddm/themes/nimbo y activa 99-nimbo.conf");
    println!("  uninstall [--dry-run]  Retira 99-nimbo.conf y el tema del sistema");
}

pub fn run_greeter_cli(repo_root: &Path, args: &GreeterCliArgs, json: bool) {
    match args.sub.as_str() {
        "status" | "st" => {
            let st = collect_greeter_status(repo_root);
            if json {
                println!("{}", st.to_json());
            } else {
                println!("Display manager:   {}", st.display_manager);
                println!("SDDM instalado:    {} (qt6 greeter: {})", if st.sddm_installed { "sí" } else { "no" }, if st.sddm_greeter_qt6 { "sí" } else { "no" });
                println!("Tema activo SDDM:  {}", st.effective_theme);
                println!("Nimbo en sistema:  {} (activo: {})", if st.nimbo_installed { "sí" } else { "no" }, if st.nimbo_active { "sí" } else { "no" });
                println!("Sync sin sudo:     {}", if st.system_sync_writable { "sí" } else { "solo estado/repo" });
                println!("Esquema/Fondo:     {} · {}", st.synced_scheme, st.synced_wallpaper);
            }
        }
        "sync" | "sincronizar" => {
            let rep = sync_greeter_for_config(repo_root);
            if json {
                println!("{}", rep.to_json());
            } else {
                println!(
                    "Nimbo Greeter sincronizado ({}, acento={}, fondo={}, sistema={}).",
                    rep.scheme_label,
                    rep.accent,
                    rep.wallpaper_file,
                    if rep.system_synced { "sí" } else { "solo estado/repo" }
                );
            }
        }
        "preview" | "test" => {
            if let Err(e) = run_greeter_preview(repo_root, json) {
                if json {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&e));
                } else {
                    eprintln!("{e}");
                }
                std::process::exit(1);
            }
        }
        "install" => {
            if let Err(e) = run_greeter_install(repo_root, args.dry_run, json) {
                if json {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&e));
                } else {
                    eprintln!("{e}");
                }
                std::process::exit(1);
            }
        }
        "uninstall" | "remove" => {
            if let Err(e) = run_greeter_uninstall(repo_root, args.dry_run, json) {
                if json {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&e));
                } else {
                    eprintln!("{e}");
                }
                std::process::exit(1);
            }
        }
        "help" => print_greeter_help(),
        other => {
            let msg = format!(
                "Subcomando desconocido para greeter: '{other}'. Usa status, sync, preview, install o uninstall."
            );
            if json {
                println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&msg));
            } else {
                eprintln!("{msg}");
            }
            std::process::exit(1);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn make_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = std::env::temp_dir().join(format!(
            "nimbo-greeter-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).expect("create temp dir");
        dir
    }

    #[test]
    fn test_parse_greeter_args() {
        assert_eq!(
            parse_greeter_args(&[]).unwrap(),
            GreeterCliArgs {
                sub: "status".into(),
                dry_run: false
            }
        );
        assert_eq!(
            parse_greeter_args(&["install".into(), "--dry-run".into()]).unwrap(),
            GreeterCliArgs {
                sub: "install".into(),
                dry_run: true
            }
        );
        assert!(parse_greeter_args(&["--bogus".into()]).is_err());
    }

    #[test]
    fn test_effective_sddm_theme_dropin_precedence() {
        let dir = make_temp_dir("sddm-dropin");
        let main_conf = dir.join("sddm.conf");
        let dropins = dir.join("sddm.conf.d");
        fs::create_dir_all(&dropins).unwrap();

        fs::write(&main_conf, "[Theme]\nCurrent=elarun\n").unwrap();
        fs::write(
            dropins.join("10-wayland-matugen.conf"),
            "[Theme]\nCurrent=matugen-minimal\n[General]\nDisplayServer=x11\n",
        )
        .unwrap();
        assert_eq!(
            resolve_effective_sddm_theme(&main_conf, &dropins).as_deref(),
            Some("matugen-minimal")
        );

        fs::write(
            dropins.join("99-nimbo.conf"),
            "# comment\n[Theme]\nCurrent=nimbo\n",
        )
        .unwrap();
        assert_eq!(
            resolve_effective_sddm_theme(&main_conf, &dropins).as_deref(),
            Some("nimbo")
        );

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_render_nimbo_colors_qml_dark_and_light() {
        let mut cfg = NimboConfig {
            theme: "dark".into(),
            dynamic_colors: false,
            color_scheme: "nimbo-tinta".into(),
            accent: "#F52E3E".into(),
            clock_24h: true,
            ..Default::default()
        };
        let dark_pal = wallpaper::palette_from_accent_hex("#F52E3E", true);
        let qml_dark = render_nimbo_colors_qml(&dark_pal, &cfg, "Nimbo Tinta", "wallpaper.png", "Tinta");
        assert!(qml_dark.contains("pragma Singleton"));
        assert!(qml_dark.contains("readonly property bool isDark: true"));
        assert!(qml_dark.contains("readonly property color textPrimary: \"#F0F2EE\""));
        assert!(qml_dark.contains("readonly property string schemeLabel: \"Nimbo Tinta\""));

        cfg.theme = "light".into();
        cfg.clock_24h = false;
        let light_pal = wallpaper::palette_from_accent_hex("#38BDF8", false);
        let qml_light = render_nimbo_colors_qml(&light_pal, &cfg, "Dinámico", "wallpaper.jpg", "Escena");
        assert!(qml_light.contains("readonly property bool isDark: false"));
        assert!(qml_light.contains("readonly property bool clock24h: false"));
        assert!(qml_light.contains("readonly property color textPrimary: \"#20262A\""));
        assert!(qml_light.contains("readonly property string wallpaperFile: \"wallpaper.jpg\""));
    }

    #[test]
    fn test_sync_greeter_in_writes_state_repo_and_skips_readonly_system() {
        let dir = make_temp_dir("sync-in");
        let state_dir = dir.join("state");
        let repo_theme = dir.join("repo_theme");
        let ro_system = dir.join("ro_sys_theme");
        fs::create_dir_all(&repo_theme).unwrap();
        fs::create_dir_all(&ro_system).unwrap();
        fs::write(repo_theme.join("metadata.desktop"), "[SddmGreeterTheme]\n").unwrap();
        fs::write(repo_theme.join("wallpaper.png"), b"oldpng").unwrap();

        let src_wp = dir.join("custom.jpg");
        fs::write(&src_wp, b"fakejpgbytes").unwrap();

        // Hacer ro_system de solo lectura (0555)
        fs::set_permissions(&ro_system, fs::Permissions::from_mode(0o555)).unwrap();

        let pal = wallpaper::palette_from_accent_hex("#DBAE63", true);
        let cfg = NimboConfig {
            dynamic_colors: false,
            color_scheme: "nimbo-oro".into(),
            accent: "#DBAE63".into(),
            ..Default::default()
        };

        let rep = sync_greeter_in(
            &state_dir,
            &repo_theme,
            &ro_system,
            &pal,
            &cfg,
            Some(&src_wp),
            "Mi Escena",
        );

        let _ = fs::set_permissions(&ro_system, fs::Permissions::from_mode(0o755));

        assert!(!rep.system_synced);
        assert_eq!(rep.scheme_label, "Nimbo Oro");
        assert_eq!(rep.wallpaper_file, "wallpaper.jpg");
        assert!(state_dir.join("greeter/NimboColors.qml").is_file());
        assert_eq!(fs::read(state_dir.join("greeter/wallpaper.jpg")).unwrap(), b"fakejpgbytes");
        assert!(repo_theme.join("NimboColors.qml").is_file());
        assert!(repo_theme.join("wallpaper.jpg").is_file());
        assert!(!repo_theme.join("wallpaper.png").exists());
        let theme_conf = fs::read_to_string(repo_theme.join("theme.conf")).unwrap();
        assert!(theme_conf.contains("background=wallpaper.jpg"));

        // Probar actualización in-place sobre directorio solo-lectura con archivos escribibles
        fs::write(ro_system.join("NimboColors.qml"), b"old").unwrap();
        fs::write(ro_system.join("wallpaper.png"), b"oldimg").unwrap();
        fs::write(ro_system.join("theme.conf"), b"oldconf").unwrap();
        fs::set_permissions(&ro_system, fs::Permissions::from_mode(0o555)).unwrap();

        let rep2 = sync_greeter_in(
            &state_dir,
            &repo_theme,
            &ro_system,
            &pal,
            &cfg,
            Some(&src_wp),
            "Mi Escena",
        );

        let _ = fs::set_permissions(&ro_system, fs::Permissions::from_mode(0o755));
        assert!(rep2.system_synced);
        assert_eq!(fs::read(ro_system.join("wallpaper.png")).unwrap(), b"fakejpgbytes");
        assert!(fs::read_to_string(ro_system.join("NimboColors.qml")).unwrap().contains("Nimbo Oro"));
        assert!(fs::read_to_string(ro_system.join("theme.conf")).unwrap().contains("background=wallpaper.png"));

        let _ = fs::remove_dir_all(&dir);
    }
}
