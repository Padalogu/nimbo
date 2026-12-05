use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::io::{Read, Write};
use std::os::unix::fs::{OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::Command;

use crate::caps;
use crate::codec::json_escape;
use crate::completions::{self, CompletionShell};
use crate::hooks::{self, HookEvent};
use crate::linker;
use crate::manifest::load_manifest;
use crate::schema::{NIMBO_SCHEMA, find_schema_entry, validate_value};
use crate::snapshot::{self, LocalBackupInfo};
use crate::system::{detect_system, which_exists};
use crate::theme::{self, ConfigPaths};
use crate::wallpaper;

pub const HYPR_USER_START: &str = "-- <<< NIMBO:USER:START >>>";
pub const HYPR_USER_END: &str = "-- <<< NIMBO:USER:END >>>";
const HYPR_AUTO_HEADER: &str = "-- Generado automáticamente por Nimbo";

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NimboConfMergeResult {
    pub content: String,
    pub changed: bool,
    pub added_keys: Vec<String>,
    pub added_sections: Vec<String>,
    pub preserved_user_keys: usize,
    pub unknown_keys: Vec<String>,
    pub invalid_keys: Vec<String>,
}

pub fn render_full_default_nimbo_conf(defaults_kv: &BTreeMap<String, String>) -> String {
    let mut out = vec![
        "# =============================================================================".to_string(),
        "# NIMBO · Configuración Declarativa del Shell + Compositor Hyprland".to_string(),
        "# Sincronizado entre dots/nimbo/defaults.conf y ~/.config/nimbo/nimbo.conf".to_string(),
        "# =============================================================================".to_string(),
    ];

    let mut cur_sec = "";
    for entry in NIMBO_SCHEMA {
        if entry.section != cur_sec {
            if !cur_sec.is_empty() {
                out.push("}".to_string());
            }
            out.push(String::new());
            out.push(format!("{} {{", entry.section));
            cur_sec = entry.section;
        }
        let scoped = entry.scoped_id();
        let val = defaults_kv
            .get(&scoped)
            .and_then(|v| validate_value(entry, v).ok())
            .unwrap_or_else(|| entry.default.to_string());
        out.push(format!("    {} = {}", entry.key, val));
    }
    if !cur_sec.is_empty() {
        out.push("}".to_string());
    }
    out.join("\n") + "\n"
}

/// Incorpora claves y secciones nuevas de `NIMBO_SCHEMA` / `defaults.conf` dentro de un `nimbo.conf`
/// existente sin pisar personalizaciones, comentarios, orden de bloques ni claves extra del usuario.
pub fn merge_nimbo_conf_preserving_user(
    existing: &str,
    defaults_kv: &BTreeMap<String, String>,
) -> Result<NimboConfMergeResult, String> {
    if existing.trim().is_empty() {
        return Err(
            "nimbo.conf existente está vacío; abortando refresh-config para evitar pérdida de configuración"
                .to_string(),
        );
    }

    let mut cur_section = String::new();
    let mut seen_sections: BTreeSet<String> = BTreeSet::new();
    let mut present_keys: BTreeSet<(String, String)> = BTreeSet::new();
    let mut preserved_user_keys = 0usize;
    let mut unknown_keys = Vec::new();
    let mut invalid_keys = Vec::new();

    for line in existing.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') {
            continue;
        }
        if !trimmed.contains('=')
            && let Some(sec_name) = trimmed.strip_suffix('{')
        {
            if !cur_section.is_empty() {
                return Err(format!(
                    "nimbo.conf tiene sección anidada o sin cerrar '{cur_section}'; abortando refresh-config"
                ));
            }
            let name = sec_name.trim().to_string();
            seen_sections.insert(name.clone());
            cur_section = name;
            continue;
        }
        if trimmed == "}" {
            if cur_section.is_empty() {
                return Err(
                    "nimbo.conf contiene llave de cierre '}' fuera de sección; abortando refresh-config"
                        .to_string(),
                );
            }
            cur_section.clear();
            continue;
        }
        if !cur_section.is_empty()
            && let Some((k_raw, v_raw)) = line.split_once('=')
        {
            let key = k_raw.trim().to_string();
            let val = v_raw.trim().trim_matches('"').to_string();
            if !key.is_empty() {
                if present_keys.insert((cur_section.clone(), key.clone())) {
                    preserved_user_keys += 1;
                }
                let scoped = format!("{cur_section}.{key}");
                if let Some(entry) = find_schema_entry(&scoped) {
                    if validate_value(entry, &val).is_err() {
                        invalid_keys.push(format!("{scoped}={val}"));
                    }
                } else {
                    unknown_keys.push(scoped);
                }
            }
        }
    }

    if !cur_section.is_empty() {
        return Err(format!(
            "nimbo.conf existente está truncado a mitad de la sección '{cur_section}'; abortando refresh-config"
        ));
    }

    let mut missing_by_section: BTreeMap<&'static str, Vec<(&'static str, String)>> =
        BTreeMap::new();
    let mut section_order: Vec<&'static str> = Vec::new();

    for entry in NIMBO_SCHEMA {
        if !section_order.contains(&entry.section) {
            section_order.push(entry.section);
        }
        let already_present = present_keys
            .iter()
            .any(|(s, k)| s == entry.section && k == entry.key);
        if !already_present {
            let scoped = entry.scoped_id();
            let val = defaults_kv
                .get(&scoped)
                .and_then(|v| validate_value(entry, v).ok())
                .unwrap_or_else(|| entry.default.to_string());
            missing_by_section
                .entry(entry.section)
                .or_default()
                .push((entry.key, val));
        }
    }

    let mut added_keys = Vec::new();
    let mut added_sections = Vec::new();
    let mut out: Vec<String> = Vec::new();
    cur_section.clear();

    for line in existing.lines() {
        let trimmed = line.trim();
        if !trimmed.starts_with('#')
            && !trimmed.contains('=')
            && let Some(sec_name) = trimmed.strip_suffix('{')
        {
            cur_section = sec_name.trim().to_string();
            out.push(line.to_string());
            continue;
        }
        if trimmed == "}" && !cur_section.is_empty() {
            if let Some(missing) = missing_by_section.get(cur_section.as_str()) {
                for (k, v) in missing {
                    out.push(format!("    {k} = {v}"));
                    added_keys.push(format!("{cur_section}.{k}"));
                }
            }
            cur_section.clear();
            out.push(line.to_string());
            continue;
        }
        out.push(line.to_string());
    }

    for sec in section_order {
        if !seen_sections.contains(sec)
            && let Some(missing) = missing_by_section.get(sec)
            && !missing.is_empty()
        {
            added_sections.push(sec.to_string());
            if out.last().is_some_and(|l| !l.trim().is_empty()) {
                out.push(String::new());
            }
            out.push(format!("{sec} {{"));
            for (k, v) in missing {
                out.push(format!("    {k} = {v}"));
                added_keys.push(format!("{sec}.{k}"));
            }
            out.push("}".to_string());
        }
    }

    let changed = !added_keys.is_empty() || !added_sections.is_empty();
    let content = if changed {
        out.join("\n") + "\n"
    } else {
        existing.to_string()
    };

    Ok(NimboConfMergeResult {
        content,
        changed,
        added_keys,
        added_sections,
        preserved_user_keys,
        unknown_keys,
        invalid_keys,
    })
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct HyprUserLuaPlan {
    pub action: &'static str, // "seed" | "add_user_markers" | "up_to_date" | "preserved_custom"
    pub changed: bool,
    pub has_user_markers: bool,
    pub user_block_lines: usize,
    pub content: String,
    pub warnings: Vec<String>,
}

fn collect_hypr_lua_warnings(raw: &str) -> Vec<String> {
    let mut warnings = Vec::new();
    if raw.contains("caelestia") {
        warnings.push(
            "hypr-user.lua contiene referencias heredadas a 'caelestia'; puedes retirarlas manualmente si no las necesitas."
                .to_string(),
        );
    }
    if raw.contains("AQ_DRM_DEVICES") && raw.contains("/dev/dri/card") {
        warnings.push(
            "hypr-user.lua referencia índices /dev/dri/card*; se recomienda usar 'nimbo gpu drm-env' (/dev/dri/by-path)."
                .to_string(),
        );
    }
    warnings
}

fn count_user_block_lines(raw: &str) -> Option<usize> {
    let mut in_block = false;
    let mut count = 0usize;
    for line in raw.lines() {
        let t = line.trim();
        if t == HYPR_USER_START {
            in_block = true;
            continue;
        }
        if t == HYPR_USER_END && in_block {
            return Some(count);
        }
        if in_block && !t.is_empty() && !t.starts_with("--") {
            count += 1;
        }
    }
    None
}

pub fn plan_hypr_user_lua_refresh(existing: Option<&str>) -> HyprUserLuaPlan {
    let Some(raw) = existing else {
        let seeded = format!(
            "-- Generado automáticamente por Nimbo · Persistente al recargar Hyprland\n\
             -- Añade tus reglas Lua personales dentro del bloque NIMBO:USER.\n\n\
             {HYPR_USER_START}\n\
             -- Ejemplo: hl.bind({{ mods = {{ 'SUPER' }}, key = 'Y', dispatcher = 'exec', args = 'kitty' }})\n\
             {HYPR_USER_END}\n"
        );
        return HyprUserLuaPlan {
            action: "seed",
            changed: true,
            has_user_markers: true,
            user_block_lines: 0,
            content: seeded,
            warnings: Vec::new(),
        };
    };

    let warnings = collect_hypr_lua_warnings(raw);
    if let Some(lines) = count_user_block_lines(raw) {
        return HyprUserLuaPlan {
            action: "up_to_date",
            changed: false,
            has_user_markers: true,
            user_block_lines: lines,
            content: raw.to_string(),
            warnings,
        };
    }

    let trimmed = raw.trim_start();
    if trimmed.starts_with(HYPR_AUTO_HEADER) {
        let mut updated = raw.to_string();
        if !updated.ends_with('\n') {
            updated.push('\n');
        }
        updated.push_str("\n-- Personalizaciones persistentes del usuario (preservadas por Nimbo Shell y refresh-config)\n");
        updated.push_str(HYPR_USER_START);
        updated.push('\n');
        updated.push_str(HYPR_USER_END);
        updated.push('\n');
        return HyprUserLuaPlan {
            action: "add_user_markers",
            changed: true,
            has_user_markers: true,
            user_block_lines: 0,
            content: updated,
            warnings,
        };
    }

    HyprUserLuaPlan {
        action: "preserved_custom",
        changed: false,
        has_user_markers: false,
        user_block_lines: raw.lines().count(),
        content: raw.to_string(),
        warnings,
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RefreshConfigCliArgs {
    pub dry_run: bool,
    pub no_backup: bool,
    pub no_reload: bool,
    pub sync_apps: bool,
    pub help: bool,
}

pub fn parse_refresh_config_args(sub_args: &[String]) -> Result<RefreshConfigCliArgs, String> {
    let mut out = RefreshConfigCliArgs {
        dry_run: false,
        no_backup: false,
        no_reload: false,
        sync_apps: false,
        help: false,
    };
    for arg in sub_args {
        match arg.as_str() {
            "--dry-run" | "--check" => out.dry_run = true,
            "--no-backup" => out.no_backup = true,
            "--no-reload" => out.no_reload = true,
            "--sync-apps" => out.sync_apps = true,
            "--help" | "-h" | "help" => out.help = true,
            other => {
                return Err(format!("Opción desconocida para refresh-config: '{other}'"));
            }
        }
    }
    Ok(out)
}

#[derive(Debug, Clone)]
pub struct RefreshConfigReport {
    pub ok: bool,
    pub dry_run: bool,
    pub nimbo_conf_path: PathBuf,
    pub hypr_user_lua_path: PathBuf,
    pub nimbo_seeded: bool,
    pub nimbo_changed: bool,
    pub added_keys: Vec<String>,
    pub added_sections: Vec<String>,
    pub preserved_user_keys: usize,
    pub unknown_keys: Vec<String>,
    pub invalid_keys: Vec<String>,
    pub hypr_action: &'static str,
    pub hypr_changed: bool,
    pub hypr_user_block_lines: usize,
    pub backup_id: Option<String>,
    pub materialized_erofs: bool,
    pub synced_apps_count: usize,
    pub reloaded_shell: bool,
    pub warnings: Vec<String>,
}

impl RefreshConfigReport {
    pub fn to_json(&self) -> String {
        let str_arr = |items: &[String]| {
            items
                .iter()
                .map(|s| format!("\"{}\"", json_escape(s)))
                .collect::<Vec<_>>()
                .join(",")
        };
        let bak_json = self
            .backup_id
            .as_ref()
            .map(|s| format!("\"{}\"", json_escape(s)))
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"ok\":{},\"dry_run\":{},\"nimbo_conf_path\":\"{}\",\"hypr_user_lua_path\":\"{}\",\"nimbo_seeded\":{},\"nimbo_changed\":{},\"added_keys\":[{}],\"added_sections\":[{}],\"preserved_user_keys\":{},\"unknown_keys\":[{}],\"invalid_keys\":[{}],\"hypr_action\":\"{}\",\"hypr_changed\":{},\"hypr_user_block_lines\":{},\"backup_id\":{},\"materialized_erofs\":{},\"synced_apps_count\":{},\"reloaded_shell\":{},\"warnings\":[{}]}}",
            self.ok,
            self.dry_run,
            json_escape(&self.nimbo_conf_path.to_string_lossy()),
            json_escape(&self.hypr_user_lua_path.to_string_lossy()),
            self.nimbo_seeded,
            self.nimbo_changed,
            str_arr(&self.added_keys),
            str_arr(&self.added_sections),
            self.preserved_user_keys,
            str_arr(&self.unknown_keys),
            str_arr(&self.invalid_keys),
            json_escape(self.hypr_action),
            self.hypr_changed,
            self.hypr_user_block_lines,
            bak_json,
            self.materialized_erofs,
            self.synced_apps_count,
            self.reloaded_shell,
            str_arr(&self.warnings),
        )
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RefreshConfigOpts {
    pub dry_run: bool,
    pub create_backup: bool,
    pub reload: bool,
    pub sync_apps: bool,
}

pub fn run_refresh_config_with_paths(
    root: &Path,
    paths: &ConfigPaths,
    hypr_user_lua_path: &Path,
    backups_dir: &Path,
    opts: RefreshConfigOpts,
) -> Result<RefreshConfigReport, String> {
    let RefreshConfigOpts {
        dry_run,
        create_backup,
        reload,
        sync_apps,
    } = opts;
    let defaults_kv = fs::read_to_string(&paths.defaults_conf)
        .map(|s| theme::parse_raw_kv_map(&s))
        .unwrap_or_default();

    let (nimbo_seeded, merge_res) = match fs::symlink_metadata(&paths.user_conf) {
        Ok(_) => {
            let real = fs::canonicalize(&paths.user_conf).map_err(|e| {
                format!(
                    "Error resolviendo ruta real de {}: {e}",
                    paths.user_conf.display()
                )
            })?;
            let existing = fs::read_to_string(&real)
                .map_err(|e| format!("Error leyendo {}: {e}", real.display()))?;
            let merged = merge_nimbo_conf_preserving_user(&existing, &defaults_kv)?;
            (false, merged)
        }
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            let seeded = if let Ok(def_raw) = fs::read_to_string(&paths.defaults_conf)
                && !def_raw.trim().is_empty()
            {
                let base_merge = merge_nimbo_conf_preserving_user(&def_raw, &defaults_kv)?;
                base_merge.content
            } else {
                render_full_default_nimbo_conf(&defaults_kv)
            };
            (
                true,
                NimboConfMergeResult {
                    content: seeded,
                    changed: true,
                    added_keys: NIMBO_SCHEMA.iter().map(|e| e.scoped_id()).collect(),
                    added_sections: Vec::new(),
                    preserved_user_keys: 0,
                    unknown_keys: Vec::new(),
                    invalid_keys: Vec::new(),
                },
            )
        }
        Err(e) => {
            return Err(format!(
                "Error inspeccionando {}: {e}",
                paths.user_conf.display()
            ));
        }
    };

    let existing_hypr = fs::read_to_string(hypr_user_lua_path).ok();
    let hypr_plan = plan_hypr_user_lua_refresh(existing_hypr.as_deref());

    let mut warnings = hypr_plan.warnings.clone();
    if !merge_res.unknown_keys.is_empty() {
        warnings.push(format!(
            "Claves personalizadas fuera de esquema preservadas en nimbo.conf: {}",
            merge_res.unknown_keys.join(", ")
        ));
    }
    if !merge_res.invalid_keys.is_empty() {
        warnings.push(format!(
            "Claves con valor fuera de rango preservadas sin sobrescribir: {}",
            merge_res.invalid_keys.join(", ")
        ));
    }

    let mut backup_id = None;
    let mut materialized_erofs = false;
    let mut synced_apps_count = 0usize;
    let mut reloaded_shell = false;

    if !dry_run {
        if let Some(cfg_dir) = paths.user_conf.parent() {
            let _ = fs::create_dir_all(cfg_dir.join("plugins"));
        }
        if let Some(state_dir) = paths.session_json.parent() {
            let _ = fs::create_dir_all(state_dir);
        }
    }

    if !dry_run && (merge_res.changed || hypr_plan.changed) {
        let _lock = theme::acquire_config_lock(&theme::lock_path_for_target(&paths.user_conf))?;
        if create_backup && (paths.user_conf.exists() || hypr_user_lua_path.exists()) {
            let bak = snapshot::create_local_config_backup(
                backups_dir,
                &paths.user_conf,
                hypr_user_lua_path,
                "refresh-config",
                None,
            )?;
            backup_id = Some(bak.id);
        }
        if merge_res.changed {
            materialized_erofs |=
                theme::write_file_erofs_safe(&paths.user_conf, merge_res.content.as_bytes())?;
        }
        if hypr_plan.changed {
            materialized_erofs |=
                theme::write_file_erofs_safe(hypr_user_lua_path, hypr_plan.content.as_bytes())?;
        }
    }

    if !dry_run && sync_apps {
        let written = wallpaper::sync_satellite_apps_for_config(root);
        synced_apps_count = written.len();
        #[cfg(not(test))]
        {
            let pal = wallpaper::palette_for_config(root);
            wallpaper::sync_hyprland_borders_for_palette(&pal);
        }
    }

    if !dry_run && reload && (merge_res.changed || hypr_plan.changed || sync_apps) {
        theme::notify_quickshell_reload(root);
        reloaded_shell = true;
    }

    Ok(RefreshConfigReport {
        ok: true,
        dry_run,
        nimbo_conf_path: paths.user_conf.clone(),
        hypr_user_lua_path: hypr_user_lua_path.to_path_buf(),
        nimbo_seeded,
        nimbo_changed: merge_res.changed,
        added_keys: merge_res.added_keys,
        added_sections: merge_res.added_sections,
        preserved_user_keys: merge_res.preserved_user_keys,
        unknown_keys: merge_res.unknown_keys,
        invalid_keys: merge_res.invalid_keys,
        hypr_action: hypr_plan.action,
        hypr_changed: hypr_plan.changed,
        hypr_user_block_lines: hypr_plan.user_block_lines,
        backup_id,
        materialized_erofs,
        synced_apps_count,
        reloaded_shell,
        warnings,
    })
}

pub fn run_refresh_config_cli(root: &Path, cli: &RefreshConfigCliArgs, json: bool) {
    if cli.help {
        println!("Uso: nimbo refresh-config [--dry-run] [--no-backup] [--no-reload] [--sync-apps] [--json]");
        return;
    }
    let paths = ConfigPaths::for_repo(root);
    let hypr_user_lua = theme::config_nimbo_dir().join("hypr-user.lua");
    let backups_dir = snapshot::default_backups_dir();
    match run_refresh_config_with_paths(
        root,
        &paths,
        &hypr_user_lua,
        &backups_dir,
        RefreshConfigOpts {
            dry_run: cli.dry_run,
            create_backup: !cli.no_backup,
            reload: !cli.no_reload,
            sync_apps: cli.sync_apps,
        },
    ) {
        Ok(rep) => {
            if json {
                println!("{}", rep.to_json());
            } else {
                let tag = if rep.dry_run { "[DRY-RUN] " } else { "" };
                println!("=== {tag}NIMBO REFRESH-CONFIG ===");
                println!(
                    "  nimbo.conf    : {} (cambios={}, sembrado={}, preservadas={}, nuevas={})",
                    rep.nimbo_conf_path.display(),
                    rep.nimbo_changed,
                    rep.nimbo_seeded,
                    rep.preserved_user_keys,
                    rep.added_keys.len()
                );
                if !rep.added_keys.is_empty() {
                    println!("  Claves añadidas: {}", rep.added_keys.join(", "));
                }
                println!(
                    "  hypr-user.lua : {} (acción={}, cambios={}, líneas bloque usuario={})",
                    rep.hypr_user_lua_path.display(),
                    rep.hypr_action,
                    rep.hypr_changed,
                    rep.hypr_user_block_lines
                );
                if let Some(ref bak) = rep.backup_id {
                    println!("  Backup local  : {bak}");
                }
                if rep.materialized_erofs {
                    println!("  EROFS/NixOS   : symlink de solo lectura materializado como archivo escribible.");
                }
                for w in &rep.warnings {
                    println!("  ! {w}");
                }
            }
        }
        Err(e) => {
            if json {
                println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&e));
            } else {
                eprintln!("{e}");
            }
            std::process::exit(1);
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct UpdateCliArgs {
    pub dry_run: bool,
    pub no_pull: bool,
    pub no_build: bool,
    pub no_link: bool,
    pub no_refresh: bool,
    pub no_snapshot: bool,
    pub no_reload: bool,
    pub no_hooks: bool,
    pub allow_dirty: bool,
    pub remote: Option<String>,
    pub branch: Option<String>,
    pub help: bool,
}

fn validate_git_ref_token(label: &str, raw: &str) -> Result<String, String> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Err(format!("El argumento de {label} no puede estar vacío."));
    }
    if trimmed.starts_with('-')
        || trimmed.contains("..")
        || trimmed.contains("@{")
        || trimmed.chars().any(|c| c.is_whitespace() || c.is_control())
    {
        return Err(format!("Valor inválido para {label}: '{raw}'"));
    }
    Ok(trimmed.to_string())
}

pub fn parse_update_args(sub_args: &[String]) -> Result<UpdateCliArgs, String> {
    let mut out = UpdateCliArgs {
        dry_run: false,
        no_pull: false,
        no_build: false,
        no_link: false,
        no_refresh: false,
        no_snapshot: false,
        no_reload: false,
        no_hooks: false,
        allow_dirty: false,
        remote: None,
        branch: None,
        help: false,
    };

    let mut i = 0usize;
    while i < sub_args.len() {
        let arg = sub_args[i].as_str();
        match arg {
            "--dry-run" | "--check" => out.dry_run = true,
            "--no-pull" => out.no_pull = true,
            "--no-build" => out.no_build = true,
            "--no-link" => out.no_link = true,
            "--no-refresh" => out.no_refresh = true,
            "--no-snapshot" => out.no_snapshot = true,
            "--no-reload" => out.no_reload = true,
            "--no-hooks" => out.no_hooks = true,
            "--allow-dirty" => out.allow_dirty = true,
            "--help" | "-h" | "help" => out.help = true,
            "--remote" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba nombre de remoto tras '--remote'".to_string());
                };
                out.remote = Some(validate_git_ref_token("--remote", v)?);
                i += 2;
                continue;
            }
            "--branch" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba nombre de rama tras '--branch'".to_string());
                };
                out.branch = Some(validate_git_ref_token("--branch", v)?);
                i += 2;
                continue;
            }
            other => {
                if let Some(v) = other.strip_prefix("--remote=") {
                    out.remote = Some(validate_git_ref_token("--remote", v)?);
                } else if let Some(v) = other.strip_prefix("--branch=") {
                    out.branch = Some(validate_git_ref_token("--branch", v)?);
                } else {
                    return Err(format!("Opción desconocida para update: '{other}'"));
                }
            }
        }
        i += 1;
    }

    Ok(out)
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct GitState {
    pub git_available: bool,
    pub is_git_repo: bool,
    pub branch: Option<String>,
    pub head_short: Option<String>,
    pub unborn_head: bool,
    pub dirty_files: Vec<String>,
    pub remotes: Vec<String>,
    pub remote_name: Option<String>,
    pub upstream: Option<String>,
    pub behind_local_tracking: Option<u64>,
}

impl GitState {
    pub fn to_json(&self) -> String {
        let opt = |v: &Option<String>| {
            v.as_ref()
                .map(|s| format!("\"{}\"", json_escape(s)))
                .unwrap_or_else(|| "null".to_string())
        };
        let behind_json = self
            .behind_local_tracking
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"git_available\":{},\"is_git_repo\":{},\"branch\":{},\"head_short\":{},\"unborn_head\":{},\"dirty_count\":{},\"remote_name\":{},\"upstream\":{},\"behind_local_tracking\":{}}}",
            self.git_available,
            self.is_git_repo,
            opt(&self.branch),
            opt(&self.head_short),
            self.unborn_head,
            self.dirty_files.len(),
            opt(&self.remote_name),
            opt(&self.upstream),
            behind_json,
        )
    }
}

fn run_git_stdout(repo_root: &Path, args: &[&str]) -> Option<String> {
    let repo_str = repo_root.to_str()?;
    let out = Command::new("git")
        .arg("-C")
        .arg(repo_str)
        .args(args)
        .output()
        .ok()?;
    if out.status.success() {
        Some(String::from_utf8_lossy(&out.stdout).trim().to_string())
    } else {
        None
    }
}

pub fn inspect_git_state(repo_root: &Path, preferred_remote: Option<&str>) -> GitState {
    let git_available = which_exists("git");
    if !git_available {
        return GitState::default();
    }
    let is_git_repo = run_git_stdout(repo_root, &["rev-parse", "--is-inside-work-tree"])
        .is_some_and(|s| s == "true");
    if !is_git_repo {
        return GitState {
            git_available: true,
            ..Default::default()
        };
    }

    let branch = run_git_stdout(repo_root, &["symbolic-ref", "--short", "HEAD"]);
    let head_short = run_git_stdout(repo_root, &["rev-parse", "--short", "HEAD"]);
    let unborn_head = head_short.is_none();

    let dirty_files = run_git_stdout(repo_root, &["status", "--porcelain"])
        .map(|s| {
            s.lines()
                .map(str::trim)
                .filter(|l| !l.is_empty())
                .map(str::to_string)
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();

    let remotes = run_git_stdout(repo_root, &["remote"])
        .map(|s| {
            s.lines()
                .map(str::trim)
                .filter(|l| !l.is_empty())
                .map(str::to_string)
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();

    let upstream = if !unborn_head {
        run_git_stdout(
            repo_root,
            &["rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}"],
        )
    } else {
        None
    };

    let remote_name = preferred_remote
        .map(str::to_string)
        .or_else(|| {
            upstream
                .as_deref()
                .and_then(|u| u.split_once('/').map(|(r, _)| r.to_string()))
        })
        .or_else(|| {
            if remotes.iter().any(|r| r == "origin") {
                Some("origin".to_string())
            } else {
                remotes.first().cloned()
            }
        });

    let behind_local_tracking = upstream.as_deref().and_then(|u| {
        let range = format!("HEAD..{u}");
        run_git_stdout(repo_root, &["rev-list", "--count", &range])
            .and_then(|s| s.parse::<u64>().ok())
    });

    GitState {
        git_available,
        is_git_repo,
        branch,
        head_short,
        unborn_head,
        dirty_files,
        remotes,
        remote_name,
        upstream,
        behind_local_tracking,
    }
}

/// Instala un binario ejecutable `0755` en `dst` escribiendo un archivo temporal en el mismo
/// directorio y ejecutando `rename(2)` atómico (seguro aunque `dst` esté en ejecución o sea symlink).
pub fn atomic_install_binary(src: &Path, dst: &Path) -> Result<(), String> {
    if !src.is_file() {
        return Err(format!("Binario fuente inexistente: {}", src.display()));
    }
    if let Some(parent) = dst.parent()
        && !parent.as_os_str().is_empty()
    {
        fs::create_dir_all(parent)
            .map_err(|e| format!("Error creando {}: {e}", parent.display()))?;
    }

    let tmp_path = PathBuf::from(format!("{}.tmp.{}", dst.display(), std::process::id()));
    let mut reader = fs::File::open(src)
        .map_err(|e| format!("Error abriendo {}: {e}", src.display()))?;
    let mut writer = fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o755)
        .open(&tmp_path)
        .map_err(|e| format!("Error creando temporal {}: {e}", tmp_path.display()))?;
    let _ = writer.set_permissions(fs::Permissions::from_mode(0o755));

    let mut buf = [0u8; 64 * 1024];
    loop {
        match reader.read(&mut buf) {
            Ok(0) => break,
            Ok(n) => {
                if let Err(e) = writer.write_all(&buf[..n]) {
                    let _ = fs::remove_file(&tmp_path);
                    return Err(format!("Error copiando binario a {}: {e}", tmp_path.display()));
                }
            }
            Err(e) => {
                let _ = fs::remove_file(&tmp_path);
                return Err(format!("Error leyendo {}: {e}", src.display()));
            }
        }
    }

    if let Err(e) = writer.sync_all() {
        let _ = fs::remove_file(&tmp_path);
        return Err(format!("Error sincronizando {}: {e}", tmp_path.display()));
    }
    drop(writer);

    if let Err(e) = fs::rename(&tmp_path, dst) {
        let _ = fs::remove_file(&tmp_path);
        return Err(format!(
            "Error instalando atómicamente {} -> {}: {e}",
            tmp_path.display(),
            dst.display()
        ));
    }

    Ok(())
}

fn target_nimbo_bin_path() -> PathBuf {
    if let Ok(home) = std::env::var("HOME")
        && !home.trim().is_empty()
    {
        return PathBuf::from(home).join(".local/bin/nimbo");
    }
    linker::expand_home("~/.local/bin/nimbo")
}

pub(crate) fn zsh_completion_cache_path() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_CACHE_HOME")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg).join("nimbo/completions.zsh");
    }
    if let Ok(home) = std::env::var("HOME")
        && !home.trim().is_empty()
    {
        return PathBuf::from(home).join(".cache/nimbo/completions.zsh");
    }
    linker::expand_home("~/.cache/nimbo/completions.zsh")
}

fn cargo_toml_has_external_deps(cargo_toml_path: &Path) -> Result<(), String> {
    let raw = fs::read_to_string(cargo_toml_path)
        .map_err(|e| format!("Error leyendo {}: {e}", cargo_toml_path.display()))?;
    let mut section = String::new();
    for line in raw.lines() {
        let trimmed = line.split('#').next().unwrap_or("").trim();
        if trimmed.is_empty() {
            continue;
        }
        if trimmed.starts_with('[') && trimmed.ends_with(']') {
            section = trimmed[1..trimmed.len() - 1].trim().to_string();
            continue;
        }
        if matches!(
            section.as_str(),
            "dependencies" | "dev-dependencies" | "build-dependencies"
        ) && trimmed.contains('=')
        {
            return Err(format!(
                "Cargo.toml viola la restricción de 0 crates externos en [{section}]: '{trimmed}'"
            ));
        }
    }
    Ok(())
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct UpdateStepOutcome {
    pub step: &'static str,
    pub status: &'static str, // "ok" | "planned" | "skipped" | "failed"
    pub detail: String,
}

impl UpdateStepOutcome {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"step\":\"{}\",\"status\":\"{}\",\"detail\":\"{}\"}}",
            json_escape(self.step),
            json_escape(self.status),
            json_escape(&self.detail),
        )
    }
}

#[derive(Debug, Clone)]
pub struct UpdateReport {
    pub ok: bool,
    pub dry_run: bool,
    pub repo_root: PathBuf,
    pub distro: String,
    pub readonly_repo: bool,
    pub git: GitState,
    pub local_backup: Option<LocalBackupInfo>,
    pub pre_snapshot_id: Option<u64>,
    pub post_snapshot_id: Option<u64>,
    pub steps: Vec<UpdateStepOutcome>,
}

impl UpdateReport {
    pub fn to_json(&self) -> String {
        let bak_json = self
            .local_backup
            .as_ref()
            .map(LocalBackupInfo::to_json)
            .unwrap_or_else(|| "null".to_string());
        let pre_json = self
            .pre_snapshot_id
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".to_string());
        let post_json = self
            .post_snapshot_id
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".to_string());
        let steps_json = self
            .steps
            .iter()
            .map(UpdateStepOutcome::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"ok\":{},\"dry_run\":{},\"repo_root\":\"{}\",\"distro\":\"{}\",\"readonly_repo\":{},\"git\":{},\"local_backup\":{},\"pre_snapshot_id\":{},\"post_snapshot_id\":{},\"steps\":[{}]}}",
            self.ok,
            self.dry_run,
            json_escape(&self.repo_root.to_string_lossy()),
            json_escape(&self.distro),
            self.readonly_repo,
            self.git.to_json(),
            bak_json,
            pre_json,
            post_json,
            steps_json,
        )
    }
}

pub fn run_update(root: &Path, cli: &UpdateCliArgs) -> Result<UpdateReport, Box<UpdateReport>> {
    let sys = detect_system();
    let cargo_toml = root.join("Cargo.toml");
    let readonly_repo =
        theme::is_path_readonly_or_nix(&cargo_toml) || theme::is_path_readonly_or_nix(root);
    let git = inspect_git_state(root, cli.remote.as_deref());
    let snap_status = snapshot::collect_snapshot_status(None);

    let mut steps: Vec<UpdateStepOutcome> = Vec::new();
    let mut local_backup: Option<LocalBackupInfo> = None;
    let mut pre_snapshot_id: Option<u64> = None;
    let mut post_snapshot_id: Option<u64> = None;

    let make_report = |ok: bool,
                       steps: Vec<UpdateStepOutcome>,
                       local_backup: Option<LocalBackupInfo>,
                       pre_snapshot_id: Option<u64>,
                       post_snapshot_id: Option<u64>| UpdateReport {
        ok,
        dry_run: cli.dry_run,
        repo_root: root.to_path_buf(),
        distro: sys.distro_id.clone(),
        readonly_repo,
        git: git.clone(),
        local_backup,
        pre_snapshot_id,
        post_snapshot_id,
        steps,
    };

    // Validar --remote explícito si pull está habilitado
    if !cli.no_pull
        && !readonly_repo
        && let Some(ref req_rem) = cli.remote
        && git.is_git_repo
        && !git.remotes.iter().any(|r| r == req_rem)
    {
        steps.push(UpdateStepOutcome {
            step: "preflight",
            status: "failed",
            detail: format!("Remoto Git '{req_rem}' no configurado en {}.", root.display()),
        });
        return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
    }

    let will_pull = !cli.no_pull
        && !readonly_repo
        && git.is_git_repo
        && !git.unborn_head
        && git.remote_name.is_some();

    if will_pull && !git.dirty_files.is_empty() && !cli.allow_dirty {
        steps.push(UpdateStepOutcome {
            step: "preflight",
            status: "failed",
            detail: format!(
                "Árbol Git con {} cambios locales sin commit; abortando pull seguro. Usa --no-pull, git stash o --allow-dirty.",
                git.dirty_files.len()
            ),
        });
        return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
    }

    let preflight_detail = if readonly_repo {
        format!(
            "Repositorio de solo lectura/NixOS ({}); se omiten pull/build/link y se refresca configuración mutable.",
            root.display()
        )
    } else if !git.is_git_repo {
        format!("Repositorio local sin .git ({})", root.display())
    } else if git.unborn_head {
        format!(
            "Repo Git en rama '{}' sin commits todavía (HEAD sin historial)",
            git.branch.as_deref().unwrap_or("main")
        )
    } else {
        format!(
            "Repo Git OK (rama={}, HEAD={}, sucio={})",
            git.branch.as_deref().unwrap_or("detached"),
            git.head_short.as_deref().unwrap_or("?"),
            git.dirty_files.len()
        )
    };
    steps.push(UpdateStepOutcome {
        step: "preflight",
        status: "ok",
        detail: preflight_detail,
    });

    let cfg_paths = ConfigPaths::for_repo(root);
    let hypr_user_lua = theme::config_nimbo_dir().join("hypr-user.lua");
    let backups_dir = snapshot::default_backups_dir();

    // Paso 2: Respaldo local XDG
    if cli.dry_run {
        steps.push(UpdateStepOutcome {
            step: "backup_local",
            status: "planned",
            detail: format!(
                "Respaldo previo en {} (nimbo.conf + hypr-user.lua)",
                backups_dir.display()
            ),
        });
    } else {
        match snapshot::create_local_config_backup(
            &backups_dir,
            &cfg_paths.user_conf,
            &hypr_user_lua,
            "pre-update",
            git.head_short.as_deref(),
        ) {
            Ok(info) => {
                steps.push(UpdateStepOutcome {
                    step: "backup_local",
                    status: "ok",
                    detail: format!("Backup local creado: {}", info.id),
                });
                local_backup = Some(info);
            }
            Err(e) => {
                steps.push(UpdateStepOutcome {
                    step: "backup_local",
                    status: "failed",
                    detail: e,
                });
                return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
            }
        }
    }

    // Paso 3: Snapshot Btrfs pre-update con snapper (solo si ALLOW_USERS o root, cero sudo)
    let can_auto_snapper = !cli.no_snapshot
        && snap_status.topology.btrfs_root
        && snap_status.snapper_available
        && snap_status.writable_without_sudo;

    if can_auto_snapper {
        match snapshot::create_pre_update_snapshot(&snap_status.selected_config, cli.dry_run) {
            Ok(out) => {
                pre_snapshot_id = out.id;
                steps.push(UpdateStepOutcome {
                    step: "snapshot_pre",
                    status: if cli.dry_run { "planned" } else { "ok" },
                    detail: if cli.dry_run {
                        format!("{} (layout={})", out.command, snap_status.topology.layout)
                    } else {
                        format!(
                            "Snapshot pre #{} creado en config '{}'",
                            out.id.unwrap_or(0),
                            out.config
                        )
                    },
                });
            }
            Err(e) => {
                steps.push(UpdateStepOutcome {
                    step: "snapshot_pre",
                    status: "failed",
                    detail: e,
                });
                return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
            }
        }
    } else {
        let reason = if cli.no_snapshot {
            "Omitido por --no-snapshot".to_string()
        } else if !snap_status.topology.btrfs_root {
            "Raíz '/' no usa Btrfs".to_string()
        } else if !snap_status.snapper_available {
            "snapper no disponible en PATH".to_string()
        } else {
            "Usuario actual sin permiso ALLOW_USERS en snapper (cero sudo automático)".to_string()
        };
        steps.push(UpdateStepOutcome {
            step: "snapshot_pre",
            status: "skipped",
            detail: reason,
        });
    }

    // Paso 4: Git pull --ff-only
    if will_pull {
        let rem = git.remote_name.as_deref().unwrap_or("origin");
        let target_branch = cli
            .branch
            .as_deref()
            .or(git.branch.as_deref())
            .unwrap_or("main");
        if cli.dry_run {
            let behind_info = git
                .behind_local_tracking
                .map(|n| format!(" (tracking local atrás por {n} commits)"))
                .unwrap_or_default();
            steps.push(UpdateStepOutcome {
                step: "git_pull",
                status: "planned",
                detail: format!(
                    "git -C {} pull --ff-only {} {}{}",
                    root.display(),
                    rem,
                    target_branch,
                    behind_info
                ),
            });
        } else {
            let repo_str = root.to_string_lossy().into_owned();
            let out = Command::new("git")
                .args(["-C", &repo_str, "pull", "--ff-only", rem, target_branch])
                .output();
            match out {
                Ok(res) if res.status.success() => {
                    let msg = String::from_utf8_lossy(&res.stdout).trim().to_string();
                    steps.push(UpdateStepOutcome {
                        step: "git_pull",
                        status: "ok",
                        detail: if msg.is_empty() {
                            format!("git pull --ff-only {rem} {target_branch} OK")
                        } else {
                            msg
                        },
                    });
                }
                Ok(res) => {
                    let err = String::from_utf8_lossy(&res.stderr).trim().to_string();
                    steps.push(UpdateStepOutcome {
                        step: "git_pull",
                        status: "failed",
                        detail: format!("git pull --ff-only falló: {err}"),
                    });
                    return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
                }
                Err(e) => {
                    steps.push(UpdateStepOutcome {
                        step: "git_pull",
                        status: "failed",
                        detail: format!("Error ejecutando git pull: {e}"),
                    });
                    return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
                }
            }
        }
    } else {
        let skip_reason = if cli.no_pull {
            "Omitido por --no-pull"
        } else if readonly_repo {
            "Repositorio de solo lectura (usa nix flake update)"
        } else if !git.is_git_repo {
            "Directorio sin repositorio .git"
        } else if git.unborn_head {
            "Rama sin commits iniciales todavía"
        } else {
            "Sin remoto Git configurado"
        };
        steps.push(UpdateStepOutcome {
            step: "git_pull",
            status: "skipped",
            detail: skip_reason.to_string(),
        });
    }

    // Paso 5: Compilación release (0 crates externos) + instalación atómica en ~/.local/bin/nimbo
    if cli.no_build || readonly_repo {
        steps.push(UpdateStepOutcome {
            step: "build_install",
            status: "skipped",
            detail: if cli.no_build {
                "Omitido por --no-build".to_string()
            } else {
                "Solo lectura/NixOS: usa nix build / home-manager switch".to_string()
            },
        });
    } else {
        if let Err(e) = cargo_toml_has_external_deps(&cargo_toml) {
            steps.push(UpdateStepOutcome {
                step: "build_install",
                status: "failed",
                detail: e,
            });
            return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
        }
        let target_bin = target_nimbo_bin_path();
        if cli.dry_run {
            steps.push(UpdateStepOutcome {
                step: "build_install",
                status: "planned",
                detail: format!(
                    "cargo build --release --manifest-path {} && instalación atómica -> {}",
                    cargo_toml.display(),
                    target_bin.display()
                ),
            });
        } else {
            if !which_exists("cargo") {
                steps.push(UpdateStepOutcome {
                    step: "build_install",
                    status: "failed",
                    detail: "No se encontró 'cargo' en PATH para compilar nimbo.".to_string(),
                });
                return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
            }
            let manifest_str = cargo_toml.to_string_lossy().into_owned();
            let build_out = Command::new("cargo")
                .args(["build", "--release", "--manifest-path", &manifest_str])
                .output();
            match build_out {
                Ok(res) if res.status.success() => {
                    let release_bin = root.join("target/release/nimbo");
                    if let Err(e) = atomic_install_binary(&release_bin, &target_bin) {
                        steps.push(UpdateStepOutcome {
                            step: "build_install",
                            status: "failed",
                            detail: e,
                        });
                        return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
                    }
                    let zsh_cache = zsh_completion_cache_path();
                    if zsh_cache.exists() || zsh_cache.parent().is_some_and(Path::is_dir) {
                        let generated = Command::new(&target_bin)
                            .args(["completions", "zsh"])
                            .output()
                            .ok()
                            .filter(|o| o.status.success() && !o.stdout.is_empty())
                            .map(|o| o.stdout)
                            .unwrap_or_else(|| {
                                completions::render_completion(CompletionShell::Zsh).into_bytes()
                            });
                        let _ = theme::write_atomic_synced(&zsh_cache, &generated);
                    }
                    steps.push(UpdateStepOutcome {
                        step: "build_install",
                        status: "ok",
                        detail: format!("Binario release compilado e instalado atómicamente en {}", target_bin.display()),
                    });
                }
                Ok(res) => {
                    let err = String::from_utf8_lossy(&res.stderr).trim().to_string();
                    steps.push(UpdateStepOutcome {
                        step: "build_install",
                        status: "failed",
                        detail: format!("cargo build --release falló: {err}"),
                    });
                    return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
                }
                Err(e) => {
                    steps.push(UpdateStepOutcome {
                        step: "build_install",
                        status: "failed",
                        detail: format!("Error invocando cargo: {e}"),
                    });
                    return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
                }
            }
        }
    }

    // Paso 6: Enlazado transaccional de dotfiles
    if cli.no_link || readonly_repo {
        steps.push(UpdateStepOutcome {
            step: "link",
            status: "skipped",
            detail: if cli.no_link {
                "Omitido por --no-link".to_string()
            } else {
                "Solo lectura/NixOS: symlinks gestionados por Home Manager".to_string()
            },
        });
    } else {
        let manifest_path = root.join("manifests/packages.toml");
        match load_manifest(&manifest_path)
            .and_then(|m| linker::apply_links(root, &m.links, cli.dry_run))
        {
            Ok(outcomes) => {
                let pending_or_new = outcomes
                    .iter()
                    .filter(|o| !o.status.starts_with("OK"))
                    .count();
                steps.push(UpdateStepOutcome {
                    step: "link",
                    status: if cli.dry_run { "planned" } else { "ok" },
                    detail: format!(
                        "{} entradas [[links]] verificadas ({} por enlazar/enlazadas)",
                        outcomes.len(),
                        pending_or_new
                    ),
                });
            }
            Err(e) => {
                steps.push(UpdateStepOutcome {
                    step: "link",
                    status: "failed",
                    detail: e,
                });
                return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
            }
        }
    }

    // Paso 7: Refresh no destructivo de nimbo.conf + hypr-user.lua
    if cli.no_refresh {
        steps.push(UpdateStepOutcome {
            step: "refresh_config",
            status: "skipped",
            detail: "Omitido por --no-refresh".to_string(),
        });
    } else {
        match run_refresh_config_with_paths(
            root,
            &cfg_paths,
            &hypr_user_lua,
            &backups_dir,
            RefreshConfigOpts {
                dry_run: cli.dry_run,
                create_backup: false,
                reload: false,
                sync_apps: false,
            },
        ) {
            Ok(rep) => {
                steps.push(UpdateStepOutcome {
                    step: "refresh_config",
                    status: if cli.dry_run { "planned" } else { "ok" },
                    detail: format!(
                        "nimbo.conf: +{} claves (preservadas={}), hypr-user.lua: {}",
                        rep.added_keys.len(),
                        rep.preserved_user_keys,
                        rep.hypr_action
                    ),
                });
            }
            Err(e) => {
                steps.push(UpdateStepOutcome {
                    step: "refresh_config",
                    status: "failed",
                    detail: e,
                });
                return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
            }
        }
    }

    // Paso 8: Refresco de capacidades, apps satélite y recarga IPC segura (sin matar procesos)
    if cli.dry_run {
        steps.push(UpdateStepOutcome {
            step: "post_sync",
            status: "planned",
            detail: format!(
                "caps --refresh + sync-apps (Kitty/Nvim/GTK/Qt6ct/Greeter){}",
                if cli.no_reload { "" } else { " + reloadConfig IPC" }
            ),
        });
    } else {
        let _ = caps::load_caps(true);
        let synced = wallpaper::sync_satellite_apps_for_config(root);
        #[cfg(not(test))]
        {
            let pal = wallpaper::palette_for_config(root);
            wallpaper::sync_hyprland_borders_for_palette(&pal);
        }
        if !cli.no_reload {
            theme::notify_quickshell_reload(root);
        }
        steps.push(UpdateStepOutcome {
            step: "post_sync",
            status: "ok",
            detail: format!(
                "caps refrescadas, {} archivos satélite sincronizados{}",
                synced.len(),
                if cli.no_reload { "" } else { ", reloadConfig IPC enviado" }
            ),
        });
    }

    // Paso 8b: Hooks de usuario post-update (seguro y no bloqueante)
    if cli.no_hooks {
        steps.push(UpdateStepOutcome {
            step: "hooks_post_update",
            status: "skipped",
            detail: "Omitido por --no-hooks".to_string(),
        });
    } else if cli.dry_run {
        let ready: Vec<String> = if cfg!(test) {
            Vec::new()
        } else {
            hooks::discover_hooks_for_event(&hooks::default_hooks_dir(), HookEvent::PostUpdate)
                .into_iter()
                .filter(|h| h.status == "ready")
                .map(|h| h.name)
                .collect()
        };
        if ready.is_empty() {
            steps.push(UpdateStepOutcome {
                step: "hooks_post_update",
                status: "skipped",
                detail: "Sin hooks post-update listos en ~/.config/nimbo/hooks".to_string(),
            });
        } else {
            steps.push(UpdateStepOutcome {
                step: "hooks_post_update",
                status: "planned",
                detail: format!("{} hook(s) post-update: {}", ready.len(), ready.join(", ")),
            });
        }
    } else {
        let fresh_git = inspect_git_state(root, cli.remote.as_deref());
        let extras = vec![
            ("NIMBO_UPDATE_DISTRO", sys.distro_id.clone()),
            (
                "NIMBO_UPDATE_BACKUP_ID",
                local_backup
                    .as_ref()
                    .map(|b| b.id.clone())
                    .unwrap_or_default(),
            ),
            (
                "NIMBO_UPDATE_PRE_SNAPSHOT",
                pre_snapshot_id.map(|id| id.to_string()).unwrap_or_default(),
            ),
            (
                "NIMBO_UPDATE_GIT_HEAD",
                fresh_git.head_short.unwrap_or_default(),
            ),
        ];
        let rep = hooks::dispatch_side_effect_hooks(root, HookEvent::PostUpdate, &extras);
        if rep.executed == 0 && rep.skipped == 0 {
            steps.push(UpdateStepOutcome {
                step: "hooks_post_update",
                status: "skipped",
                detail: "Sin hooks post-update configurados".to_string(),
            });
        } else {
            steps.push(UpdateStepOutcome {
                step: "hooks_post_update",
                status: "ok",
                detail: format!(
                    "Hooks post-update: ok={}, omitidos={}, fallos={}, timeout={}",
                    rep.succeeded, rep.skipped, rep.failed, rep.timed_out
                ),
            });
        }
    }

    // Paso 9: Snapshot Btrfs post-update emparejado
    if can_auto_snapper {
        if cli.dry_run {
            steps.push(UpdateStepOutcome {
                step: "snapshot_post",
                status: "planned",
                detail: format!(
                    "snapper --config {} create --type post --pre-number <PRE_ID> --description nimbo: post-update",
                    snap_status.selected_config
                ),
            });
        } else if let Some(pre_id) = pre_snapshot_id {
            match snapshot::create_post_update_snapshot(&snap_status.selected_config, pre_id, false) {
                Ok(out) => {
                    post_snapshot_id = out.id;
                    steps.push(UpdateStepOutcome {
                        step: "snapshot_post",
                        status: "ok",
                        detail: format!(
                            "Snapshot post #{} emparejado con pre #{}",
                            out.id.unwrap_or(0),
                            pre_id
                        ),
                    });
                }
                Err(e) => {
                    steps.push(UpdateStepOutcome {
                        step: "snapshot_post",
                        status: "failed",
                        detail: e,
                    });
                    return Err(Box::new(make_report(false, steps, local_backup, pre_snapshot_id, post_snapshot_id)));
                }
            }
        }
    } else {
        steps.push(UpdateStepOutcome {
            step: "snapshot_post",
            status: "skipped",
            detail: "Sin snapshot pre activo".to_string(),
        });
    }

    Ok(make_report(
        true,
        steps,
        local_backup,
        pre_snapshot_id,
        post_snapshot_id,
    ))
}

pub fn run_update_cli(root: &Path, cli: &UpdateCliArgs, json: bool) {
    if cli.help {
        println!("Uso: nimbo update [--dry-run|--check] [--no-pull] [--no-build] [--no-link] [--no-refresh] [--no-snapshot] [--no-reload] [--no-hooks] [--allow-dirty] [--remote <name>] [--branch <name>] [--json]");
        return;
    }
    match run_update(root, cli) {
        Ok(rep) => {
            if json {
                println!("{}", rep.to_json());
            } else {
                let tag = if rep.dry_run { "[DRY-RUN] " } else { "" };
                println!("=== {tag}NIMBO UPDATE ({}) ===", rep.distro);
                for st in &rep.steps {
                    println!("  [{:<7}] {:<14} : {}", st.status, st.step, st.detail);
                }
            }
        }
        Err(rep) => {
            if json {
                println!("{}", rep.to_json());
            } else {
                eprintln!("=== NIMBO UPDATE ABORTADO ===");
                for st in &rep.steps {
                    eprintln!("  [{:<7}] {:<14} : {}", st.status, st.step, st.detail);
                }
            }
            std::process::exit(1);
        }
    }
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
            "nimbo-lifecycle-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).expect("create temp dir");
        dir
    }

    #[test]
    fn test_merge_nimbo_conf_preserves_user_values_comments_unknowns_and_adds_missing() {
        let mut defaults = BTreeMap::new();
        defaults.insert("appearance.theme".to_string(), "dark".to_string());
        defaults.insert("appearance.accent".to_string(), "#F52E3E".to_string());
        defaults.insert("bar.position".to_string(), "bottom".to_string());

        let existing = "\
# Comentario personal arriba
appearance {
    # Mi acento oro personal
    accent = #DBAE63
    mi_clave_extra = mantener_siempre
    window_radius = 999
}

bar {
    position = top
}
";

        let merged = merge_nimbo_conf_preserving_user(existing, &defaults).expect("merge ok");
        assert!(merged.changed);
        assert!(merged.content.contains("# Comentario personal arriba"));
        assert!(merged.content.contains("# Mi acento oro personal"));
        // Personalización de usuario intacta
        assert!(merged.content.contains("    accent = #DBAE63"));
        assert!(merged.content.contains("    position = top"));
        assert!(merged.content.contains("    mi_clave_extra = mantener_siempre"));
        // Valor fuera de rango se preserva intacto y solo se reporta como advertencia
        assert!(merged.content.contains("    window_radius = 999"));
        assert!(merged.invalid_keys.iter().any(|k| k.contains("appearance.window_radius=999")));
        assert_eq!(merged.unknown_keys, vec!["appearance.mi_clave_extra"]);
        // Clave faltante de appearance y sección nueva añadida (p. ej. widgets)
        assert!(merged.content.contains("    theme = dark"));
        assert!(merged.added_keys.iter().any(|k| k == "appearance.theme"));
        assert!(merged.added_sections.iter().any(|s| s == "widgets"));
        assert!(merged.content.contains("widgets {\n"));

        // Segunda pasada es 100% idempotente
        let second =
            merge_nimbo_conf_preserving_user(&merged.content, &defaults).expect("idempotent");
        assert!(!second.changed);
        assert!(second.added_keys.is_empty());
        assert!(second.added_sections.is_empty());
        assert_eq!(second.content, merged.content);

        // Vacío o truncado abortan con error
        assert!(merge_nimbo_conf_preserving_user("   \n", &defaults).is_err());
        assert!(merge_nimbo_conf_preserving_user("appearance {\n  theme = dark\n", &defaults).is_err());
    }

    #[test]
    fn test_hypr_user_lua_plan_preserves_custom_and_adds_markers_safely() {
        // 1. Seed si no existe
        let seeded = plan_hypr_user_lua_refresh(None);
        assert_eq!(seeded.action, "seed");
        assert!(seeded.changed);
        assert!(seeded.content.contains(HYPR_USER_START));
        assert!(seeded.content.contains(HYPR_USER_END));

        // 2. Archivo auto-generado previo sin marcadores -> agrega marcadores sin tocar contenido previo
        let auto_prev = "-- Generado automáticamente por Nimbo Shell · Persistente\nhl.config({ general = { gaps_in = 12 } })\n";
        let added = plan_hypr_user_lua_refresh(Some(auto_prev));
        assert_eq!(added.action, "add_user_markers");
        assert!(added.changed);
        assert!(added.content.starts_with(auto_prev));
        assert!(added.content.contains(HYPR_USER_START));
        assert!(added.content.contains(HYPR_USER_END));

        // 3. Ya con marcadores -> intacto y cuenta líneas de usuario
        let with_user = format!(
            "-- Generado automáticamente por Nimbo\nhl.config({{}})\n{HYPR_USER_START}\n-- comentario\nhl.bind({{ key = 'Y' }})\n{HYPR_USER_END}\n"
        );
        let up_to_date = plan_hypr_user_lua_refresh(Some(&with_user));
        assert_eq!(up_to_date.action, "up_to_date");
        assert!(!up_to_date.changed);
        assert_eq!(up_to_date.user_block_lines, 1);

        // 4. Archivo escrito manualmente por usuario -> preserved_custom sin modificar 1 byte
        let custom = "-- Mi config Lua artesanal\nhl.bind({ key = 'K' })\n";
        let preserved = plan_hypr_user_lua_refresh(Some(custom));
        assert_eq!(preserved.action, "preserved_custom");
        assert!(!preserved.changed);
        assert_eq!(preserved.content, custom);
    }

    #[test]
    fn test_refresh_config_dry_run_and_erofs_materialization() {
        let dir = make_temp_dir("refresh-erofs");
        let ro_store = dir.join("nix_store");
        let cfg_dir = dir.join("config/nimbo");
        let defaults_path = dir.join("dots/nimbo/defaults.conf");
        let backups_dir = dir.join("state/backups");
        fs::create_dir_all(&ro_store).unwrap();
        fs::create_dir_all(&cfg_dir).unwrap();
        fs::create_dir_all(defaults_path.parent().unwrap()).unwrap();

        fs::write(
            &defaults_path,
            "appearance {\n    theme = dark\n    accent = #F52E3E\n}\n",
        )
        .unwrap();

        let store_conf = ro_store.join("nimbo.conf");
        let ro_content = "appearance {\n    accent = #DBAE63\n}\n";
        fs::write(&store_conf, ro_content).unwrap();
        fs::set_permissions(&store_conf, fs::Permissions::from_mode(0o444)).unwrap();
        fs::set_permissions(&ro_store, fs::Permissions::from_mode(0o555)).unwrap();

        let user_conf = cfg_dir.join("nimbo.conf");
        symlink(&store_conf, &user_conf).unwrap();
        let hypr_lua = cfg_dir.join("hypr-user.lua");

        let paths = ConfigPaths {
            defaults_conf: defaults_path,
            user_conf: user_conf.clone(),
            session_json: dir.join("state/session.json"),
        };

        // 1. Dry-run no muta nada ni crea backup
        let dry = run_refresh_config_with_paths(
            &dir,
            &paths,
            &hypr_lua,
            &backups_dir,
            RefreshConfigOpts {
                dry_run: true,
                create_backup: true,
                reload: false,
                sync_apps: false,
            },
        )
        .expect("dry run ok");
        assert!(dry.dry_run);
        assert!(dry.nimbo_changed);
        assert!(dry.hypr_changed);
        assert!(dry.backup_id.is_none());
        assert!(!hypr_lua.exists());
        assert!(!cfg_dir.join("plugins").exists());
        assert!(
            fs::symlink_metadata(&user_conf)
                .unwrap()
                .file_type()
                .is_symlink()
        );

        // 2. Real: materializa symlink read-only y crea backup local
        let live = run_refresh_config_with_paths(
            &dir,
            &paths,
            &hypr_lua,
            &backups_dir,
            RefreshConfigOpts {
                dry_run: false,
                create_backup: true,
                reload: false,
                sync_apps: false,
            },
        );
        let _ = fs::set_permissions(&ro_store, fs::Permissions::from_mode(0o755));
        let _ = fs::set_permissions(&store_conf, fs::Permissions::from_mode(0o644));
        let rep = live.expect("live refresh ok");
        assert!(rep.materialized_erofs);
        assert!(rep.backup_id.is_some());
        assert!(
            !fs::symlink_metadata(&user_conf)
                .unwrap()
                .file_type()
                .is_symlink()
        );
        let new_conf = fs::read_to_string(&user_conf).unwrap();
        assert!(new_conf.contains("    accent = #DBAE63"));
        assert!(new_conf.contains("    theme = dark"));
        assert_eq!(fs::read_to_string(&store_conf).unwrap(), ro_content);
        assert!(fs::read_to_string(&hypr_lua).unwrap().contains(HYPR_USER_START));
        assert!(cfg_dir.join("plugins").is_dir());
        assert!(dir.join("state").is_dir());

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_atomic_install_binary_replaces_symlink_without_touching_target() {
        let dir = make_temp_dir("atomic-bin");
        let bin_dir = dir.join("bin");
        fs::create_dir_all(&bin_dir).unwrap();

        let legacy_ractor = bin_dir.join("ractor");
        fs::write(&legacy_ractor, b"legacy-ractor-bytes").unwrap();
        let dst_nimbo = bin_dir.join("nimbo");
        symlink(&legacy_ractor, &dst_nimbo).unwrap();

        let built = dir.join("target_nimbo");
        fs::write(&built, b"new-nimbo-release-bytes").unwrap();

        atomic_install_binary(&built, &dst_nimbo).expect("atomic install ok");

        assert!(
            !fs::symlink_metadata(&dst_nimbo)
                .unwrap()
                .file_type()
                .is_symlink()
        );
        assert_eq!(fs::read(&dst_nimbo).unwrap(), b"new-nimbo-release-bytes");
        assert_eq!(fs::read(&legacy_ractor).unwrap(), b"legacy-ractor-bytes");
        let mode = fs::metadata(&dst_nimbo).unwrap().permissions().mode() & 0o777;
        assert_eq!(mode, 0o755);

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_parse_update_args_and_dirty_repo_preflight_guard() {
        let parsed = parse_update_args(&[
            "--check".into(),
            "--no-snapshot".into(),
            "--remote".into(),
            "upstream".into(),
            "--branch=main".into(),
        ])
        .expect("parse update ok");
        assert!(parsed.dry_run);
        assert!(parsed.no_snapshot);
        assert_eq!(parsed.remote.as_deref(), Some("upstream"));
        assert_eq!(parsed.branch.as_deref(), Some("main"));

        assert!(parse_update_args(&["--remote".into(), "--bad".into()]).is_err());
        assert!(parse_update_args(&["--branch=a..b".into()]).is_err());
        assert!(parse_update_args(&["--unknown".into()]).is_err());

        // Repo git con commit + remoto + working tree sucio debe abortar en preflight antes de mutar
        if which_exists("git") {
            let dir = make_temp_dir("dirty-guard");
            fs::write(dir.join("Cargo.toml"), "[package]\nname=\"nimbo\"\nversion=\"0.1.0\"\n").unwrap();
            assert!(Command::new("git").args(["-C", dir.to_str().unwrap(), "init", "-q"]).output().unwrap().status.success());
            let _ = Command::new("git").args(["-C", dir.to_str().unwrap(), "config", "user.email", "test@nimbo.local"]).output();
            let _ = Command::new("git").args(["-C", dir.to_str().unwrap(), "config", "user.name", "Nimbo Test"]).output();
            let _ = Command::new("git").args(["-C", dir.to_str().unwrap(), "add", "Cargo.toml"]).output();
            let _ = Command::new("git").args(["-C", dir.to_str().unwrap(), "commit", "-q", "-m", "init"]).output();
            let _ = Command::new("git").args(["-C", dir.to_str().unwrap(), "remote", "add", "origin", "https://example.invalid/nimbo.git"]).output();
            // Ensuciar working tree
            fs::write(dir.join("dirty.txt"), "untracked").unwrap();

            let cli = parse_update_args(&["--dry-run".into()]).unwrap();
            let err_rep = run_update(&dir, &cli).expect_err("dirty repo must abort pull");
            assert!(!err_rep.ok);
            assert_eq!(err_rep.steps[0].step, "preflight");
            assert_eq!(err_rep.steps[0].status, "failed");

            // Con --no-pull --no-build --no-link --no-refresh --no-snapshot --dry-run debe completar ok
            let safe_cli = parse_update_args(&[
                "--dry-run".into(),
                "--no-pull".into(),
                "--no-build".into(),
                "--no-link".into(),
                "--no-refresh".into(),
                "--no-snapshot".into(),
            ])
            .unwrap();
            let ok_rep = run_update(&dir, &safe_cli).expect("dry-run without pull succeeds");
            assert!(ok_rep.ok);
            let _ = fs::remove_dir_all(&dir);
        }
    }
}
