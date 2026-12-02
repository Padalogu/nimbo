use std::collections::BTreeMap;
use std::fs;
use std::os::unix::fs::{MetadataExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{SystemTime, UNIX_EPOCH};

use crate::codec::{JsonValue, json_escape, parse_json};
use crate::system::which_exists;
use crate::theme;

pub const MAX_LOCAL_BACKUPS: usize = 20;
const DEFAULT_SNAPPER_CONFIG: &str = "root";

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BtrfsTopology {
    pub btrfs_root: bool,
    pub root_subvol: Option<String>,
    pub home_btrfs: bool,
    pub home_subvol: Option<String>,
    pub layout: &'static str,
    pub recommended_rollback_mode: &'static str,
}

impl BtrfsTopology {
    pub fn to_json(&self) -> String {
        let opt_str = |v: &Option<String>| {
            v.as_ref()
                .map(|s| format!("\"{}\"", json_escape(s)))
                .unwrap_or_else(|| "null".to_string())
        };
        format!(
            "{{\"btrfs_root\":{},\"root_subvol\":{},\"home_btrfs\":{},\"home_subvol\":{},\"layout\":\"{}\",\"recommended_rollback_mode\":\"{}\"}}",
            self.btrfs_root,
            opt_str(&self.root_subvol),
            self.home_btrfs,
            opt_str(&self.home_subvol),
            json_escape(self.layout),
            json_escape(self.recommended_rollback_mode),
        )
    }
}

pub fn is_btrfs_root_in_mounts(mounts: &str) -> bool {
    mounts.lines().any(|line| {
        let mut cols = line.split_whitespace();
        let _dev = cols.next();
        let mount_point = cols.next();
        let fstype = cols.next();
        mount_point == Some("/") && fstype == Some("btrfs")
    })
}

pub fn detect_btrfs_root() -> bool {
    fs::read_to_string("/proc/mounts")
        .map(|raw| is_btrfs_root_in_mounts(&raw))
        .unwrap_or(false)
}

pub fn detect_snapshot_tool() -> &'static str {
    if which_exists("snapper") {
        "snapper"
    } else if which_exists("timeshift") {
        "timeshift"
    } else {
        "none"
    }
}

fn extract_subvol_opt(opts: &str) -> Option<String> {
    for part in opts.split(',') {
        if let Some(sv) = part.strip_prefix("subvol=")
            && !sv.trim().is_empty()
        {
            return Some(sv.trim().to_string());
        }
    }
    None
}

pub fn parse_btrfs_topology_from_mounts(mounts: &str) -> BtrfsTopology {
    let mut btrfs_root = false;
    let mut root_subvol = None;
    let mut home_btrfs = false;
    let mut home_subvol = None;

    for line in mounts.lines() {
        let mut cols = line.split_whitespace();
        let _dev = cols.next();
        let Some(mount_point) = cols.next() else {
            continue;
        };
        let Some(fstype) = cols.next() else {
            continue;
        };
        let opts = cols.next().unwrap_or("");
        if mount_point == "/" && fstype == "btrfs" {
            btrfs_root = true;
            root_subvol = extract_subvol_opt(opts);
        } else if mount_point == "/home" && fstype == "btrfs" {
            home_btrfs = true;
            home_subvol = extract_subvol_opt(opts);
        }
    }

    let (layout, recommended_rollback_mode) = if !btrfs_root {
        ("non-btrfs", "unsupported")
    } else if root_subvol
        .as_deref()
        .is_some_and(|s| s.contains(".snapshots/"))
    {
        ("snapper-default-subvol", "native")
    } else {
        ("flat-subvol", "undochange")
    };

    BtrfsTopology {
        btrfs_root,
        root_subvol,
        home_btrfs,
        home_subvol,
        layout,
        recommended_rollback_mode,
    }
}

pub fn detect_btrfs_topology() -> BtrfsTopology {
    fs::read_to_string("/proc/mounts")
        .map(|raw| parse_btrfs_topology_from_mounts(&raw))
        .unwrap_or_else(|_| parse_btrfs_topology_from_mounts(""))
}

pub fn is_valid_snapper_config(name: &str) -> bool {
    !name.is_empty()
        && name.len() <= 64
        && name
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-')
}

pub fn validate_description(desc: &str) -> Result<String, String> {
    if desc.contains('\0') || desc.contains('\n') || desc.contains('\r') {
        return Err("La descripción del snapshot no puede contener saltos de línea ni NUL.".to_string());
    }
    let trimmed = desc.trim();
    if trimmed.chars().count() > 200 {
        return Err("La descripción del snapshot excede el máximo de 200 caracteres.".to_string());
    }
    if trimmed.is_empty() {
        return Ok("nimbo: manual snapshot".to_string());
    }
    Ok(trimmed.to_string())
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SnapperConfigEntry {
    pub config: String,
    pub subvolume: String,
}

impl SnapperConfigEntry {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"config\":\"{}\",\"subvolume\":\"{}\"}}",
            json_escape(&self.config),
            json_escape(&self.subvolume)
        )
    }
}

pub fn parse_snapper_configs_json(raw: &str) -> Result<Vec<SnapperConfigEntry>, String> {
    let val = parse_json(raw)?;
    let arr = val
        .get("configs")
        .and_then(JsonValue::as_array)
        .ok_or_else(|| "Salida JSON de `snapper list-configs` sin arreglo 'configs'.".to_string())?;
    let mut out = Vec::with_capacity(arr.len());
    for item in arr {
        let Some(cfg) = item.get("config").and_then(JsonValue::as_str) else {
            continue;
        };
        let subvol = item
            .get("subvolume")
            .and_then(JsonValue::as_str)
            .unwrap_or("/");
        out.push(SnapperConfigEntry {
            config: cfg.to_string(),
            subvolume: subvol.to_string(),
        });
    }
    Ok(out)
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SnapperRecord {
    pub number: u64,
    pub snap_type: String,
    pub pre_number: Option<u64>,
    pub date: String,
    pub user: String,
    pub cleanup: String,
    pub description: String,
    pub userdata: BTreeMap<String, String>,
    pub is_nimbo: bool,
}

impl SnapperRecord {
    pub fn to_json(&self) -> String {
        let pre_json = self
            .pre_number
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".to_string());
        let ud_map: BTreeMap<String, JsonValue> = self
            .userdata
            .iter()
            .map(|(k, v)| (k.clone(), JsonValue::Str(v.clone())))
            .collect();
        format!(
            "{{\"number\":{},\"type\":\"{}\",\"pre_number\":{},\"date\":\"{}\",\"user\":\"{}\",\"cleanup\":\"{}\",\"description\":\"{}\",\"userdata\":{},\"is_nimbo\":{}}}",
            self.number,
            json_escape(&self.snap_type),
            pre_json,
            json_escape(&self.date),
            json_escape(&self.user),
            json_escape(&self.cleanup),
            json_escape(&self.description),
            JsonValue::Object(ud_map).to_json_string(),
            self.is_nimbo,
        )
    }
}

fn parse_userdata_value(val: Option<&JsonValue>) -> BTreeMap<String, String> {
    let mut map = BTreeMap::new();
    match val {
        Some(JsonValue::Object(obj)) => {
            for (k, v) in obj {
                map.insert(k.clone(), v.display_scalar());
            }
        }
        Some(JsonValue::Str(s)) => {
            for pair in s.split(',') {
                if let Some((k, v)) = pair.split_once('=') {
                    let kk = k.trim();
                    if !kk.is_empty() {
                        map.insert(kk.to_string(), v.trim().to_string());
                    }
                }
            }
        }
        _ => {}
    }
    map
}

pub fn parse_snapper_list_json(raw: &str, config: &str) -> Result<Vec<SnapperRecord>, String> {
    let val = parse_json(raw)?;
    let obj = val
        .as_object()
        .ok_or_else(|| "Salida JSON de `snapper list` no es un objeto.".to_string())?;

    let arr = obj
        .get(config)
        .and_then(JsonValue::as_array)
        .or_else(|| obj.values().find_map(JsonValue::as_array))
        .ok_or_else(|| {
            format!("Salida JSON de `snapper list` sin arreglo para configuración '{config}'.")
        })?;

    let mut records = Vec::with_capacity(arr.len());
    for item in arr {
        let Some(num_f) = item.get("number").and_then(JsonValue::as_f64) else {
            continue;
        };
        if !num_f.is_finite() || num_f < 0.0 {
            continue;
        }
        let number = num_f as u64;
        let snap_type = item
            .get("type")
            .and_then(JsonValue::as_str)
            .unwrap_or("single")
            .to_string();
        let pre_number = item
            .get("pre-number")
            .and_then(JsonValue::as_f64)
            .filter(|n| n.is_finite() && *n >= 0.0)
            .map(|n| n as u64);
        let date = item
            .get("date")
            .and_then(JsonValue::as_str)
            .unwrap_or("")
            .to_string();
        let user = item
            .get("user")
            .and_then(JsonValue::as_str)
            .unwrap_or("")
            .to_string();
        let cleanup = item
            .get("cleanup")
            .and_then(JsonValue::as_str)
            .unwrap_or("")
            .to_string();
        let description = item
            .get("description")
            .and_then(JsonValue::as_str)
            .unwrap_or("")
            .to_string();
        let userdata = parse_userdata_value(item.get("userdata"));
        let is_nimbo = userdata
            .get("nimbo")
            .is_some_and(|v| v == "true" || v == "1")
            || description.to_ascii_lowercase().starts_with("nimbo:");

        records.push(SnapperRecord {
            number,
            snap_type,
            pre_number,
            date,
            user,
            cleanup,
            description,
            userdata,
            is_nimbo,
        });
    }
    Ok(records)
}

pub fn parse_snapper_allow_users_json(raw: &str) -> Vec<String> {
    let Ok(val) = parse_json(raw) else {
        return Vec::new();
    };
    let Some(raw_users) = val.get("ALLOW_USERS").and_then(JsonValue::as_str) else {
        return Vec::new();
    };
    raw_users
        .split(|c: char| c.is_whitespace() || c == ',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_string)
        .collect()
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SnapperDiffEntry {
    pub flags: String,
    pub kind: &'static str,
    pub path: String,
}

impl SnapperDiffEntry {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"flags\":\"{}\",\"kind\":\"{}\",\"path\":\"{}\"}}",
            json_escape(&self.flags),
            json_escape(self.kind),
            json_escape(&self.path)
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct SnapperDiffSummary {
    pub added: usize,
    pub removed: usize,
    pub modified: usize,
    pub metadata: usize,
    pub total: usize,
    pub entries: Vec<SnapperDiffEntry>,
}

impl SnapperDiffSummary {
    pub fn to_json(&self) -> String {
        let items = self
            .entries
            .iter()
            .map(SnapperDiffEntry::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"added\":{},\"removed\":{},\"modified\":{},\"metadata\":{},\"total\":{},\"entries\":[{}]}}",
            self.added, self.removed, self.modified, self.metadata, self.total, items
        )
    }
}

pub fn parse_snapper_status_lines(raw: &str, entries_limit: Option<usize>) -> SnapperDiffSummary {
    let mut summary = SnapperDiffSummary::default();
    for raw_line in raw.lines() {
        let trimmed = raw_line.trim_start();
        if trimmed.is_empty() {
            continue;
        }
        let Some(split_idx) = trimmed.find(char::is_whitespace) else {
            continue;
        };
        let flags = &trimmed[..split_idx];
        let path = trimmed[split_idx..].trim_start();
        if flags.is_empty() || path.is_empty() {
            continue;
        }
        let kind = if flags.starts_with('+') {
            summary.added += 1;
            "added"
        } else if flags.starts_with('-') {
            summary.removed += 1;
            "removed"
        } else if flags.starts_with('c') || flags.starts_with('t') {
            summary.modified += 1;
            "modified"
        } else {
            summary.metadata += 1;
            "metadata"
        };
        summary.total += 1;
        let within_limit = entries_limit.is_none_or(|lim| summary.entries.len() < lim);
        if within_limit {
            summary.entries.push(SnapperDiffEntry {
                flags: flags.to_string(),
                kind,
                path: path.to_string(),
            });
        }
    }
    summary
}

fn current_euid() -> u32 {
    fs::metadata("/proc/self").map(|m| m.uid()).unwrap_or(1000)
}

fn current_username() -> String {
    std::env::var("USER")
        .ok()
        .filter(|s| !s.trim().is_empty())
        .or_else(|| std::env::var("LOGNAME").ok())
        .unwrap_or_else(|| "usuario".to_string())
}

fn run_snapper_args(args: &[&str]) -> Result<String, String> {
    let out = Command::new("snapper")
        .args(args)
        .output()
        .map_err(|e| format!("No se pudo invocar 'snapper': {e}"))?;
    if out.status.success() {
        Ok(String::from_utf8_lossy(&out.stdout).into_owned())
    } else {
        let stderr = String::from_utf8_lossy(&out.stderr).trim().to_string();
        let stdout = String::from_utf8_lossy(&out.stdout).trim().to_string();
        let detail = if !stderr.is_empty() { stderr } else { stdout };
        Err(format!(
            "snapper {} falló (código {:?}): {}",
            args.join(" "),
            out.status.code(),
            if detail.is_empty() {
                "sin detalle"
            } else {
                detail.as_str()
            }
        ))
    }
}

pub fn list_snapper_configs() -> Result<Vec<SnapperConfigEntry>, String> {
    if !which_exists("snapper") {
        return Ok(Vec::new());
    }
    let raw = run_snapper_args(&["--jsonout", "list-configs"])?;
    parse_snapper_configs_json(&raw)
}

pub fn query_snapper_allow_users(config: &str) -> Vec<String> {
    if !is_valid_snapper_config(config) || !which_exists("snapper") {
        return Vec::new();
    }
    match run_snapper_args(&["--jsonout", "--config", config, "get-config"]) {
        Ok(raw) => parse_snapper_allow_users_json(&raw),
        Err(_) => Vec::new(),
    }
}

pub fn list_snapper_snapshots(
    config: &str,
    nimbo_only: bool,
    limit: Option<usize>,
) -> Result<Vec<SnapperRecord>, String> {
    if !is_valid_snapper_config(config) {
        return Err(format!("Nombre de configuración snapper inválido: '{config}'"));
    }
    if !which_exists("snapper") {
        return Err("El binario 'snapper' no está disponible en PATH.".to_string());
    }
    let raw = run_snapper_args(&[
        "--jsonout",
        "--config",
        config,
        "list",
        "--disable-used-space",
        "--columns",
        "number,type,pre-number,date,user,cleanup,description,userdata",
    ])?;
    let mut records = parse_snapper_list_json(&raw, config)?;
    if nimbo_only {
        records.retain(|r| r.is_nimbo);
    }
    if let Some(lim) = limit
        && lim > 0
        && records.len() > lim
    {
        let start = records.len() - lim;
        records = records.split_off(start);
    }
    Ok(records)
}

#[derive(Debug, Clone)]
pub struct SnapshotStatusReport {
    pub topology: BtrfsTopology,
    pub snapshot_tool: &'static str,
    pub snapper_available: bool,
    pub snapper_configs: Vec<SnapperConfigEntry>,
    pub selected_config: String,
    pub home_covered_by_snapper: bool,
    pub allow_users: Vec<String>,
    pub writable_without_sudo: bool,
    pub local_backups_dir: PathBuf,
    pub local_backups_count: usize,
    pub notes: Vec<String>,
}

impl SnapshotStatusReport {
    pub fn to_json(&self) -> String {
        let cfgs_json = self
            .snapper_configs
            .iter()
            .map(SnapperConfigEntry::to_json)
            .collect::<Vec<_>>()
            .join(",");
        let allow_json = self
            .allow_users
            .iter()
            .map(|u| format!("\"{}\"", json_escape(u)))
            .collect::<Vec<_>>()
            .join(",");
        let notes_json = self
            .notes
            .iter()
            .map(|n| format!("\"{}\"", json_escape(n)))
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"btrfs_root\":{},\"topology\":{},\"snapshot_tool\":\"{}\",\"snapper_available\":{},\"selected_config\":\"{}\",\"snapper_configs\":[{}],\"home_covered_by_snapper\":{},\"allow_users\":[{}],\"writable_without_sudo\":{},\"local_backups_dir\":\"{}\",\"local_backups_count\":{},\"notes\":[{}]}}",
            self.topology.btrfs_root,
            self.topology.to_json(),
            json_escape(self.snapshot_tool),
            self.snapper_available,
            json_escape(&self.selected_config),
            cfgs_json,
            self.home_covered_by_snapper,
            allow_json,
            self.writable_without_sudo,
            json_escape(&self.local_backups_dir.to_string_lossy()),
            self.local_backups_count,
            notes_json,
        )
    }
}

pub fn collect_snapshot_status(config_opt: Option<&str>) -> SnapshotStatusReport {
    let topology = detect_btrfs_topology();
    let snapshot_tool = detect_snapshot_tool();
    let snapper_available = which_exists("snapper");
    let mut notes = Vec::new();

    let snapper_configs = if snapper_available {
        match list_snapper_configs() {
            Ok(cfgs) => cfgs,
            Err(e) => {
                notes.push(format!("No se pudieron listar configs snapper: {e}"));
                Vec::new()
            }
        }
    } else {
        Vec::new()
    };

    let selected_config = config_opt
        .filter(|c| is_valid_snapper_config(c))
        .map(str::to_string)
        .or_else(|| {
            snapper_configs
                .iter()
                .find(|c| c.subvolume == "/" || c.config == DEFAULT_SNAPPER_CONFIG)
                .map(|c| c.config.clone())
        })
        .unwrap_or_else(|| DEFAULT_SNAPPER_CONFIG.to_string());

    let allow_users = if snapper_available && snapper_configs.iter().any(|c| c.config == selected_config) {
        query_snapper_allow_users(&selected_config)
    } else {
        Vec::new()
    };

    let user = current_username();
    let writable_without_sudo = snapper_available
        && snapper_configs.iter().any(|c| c.config == selected_config)
        && (current_euid() == 0 || allow_users.iter().any(|u| u == &user));

    let home_covered_by_snapper = snapper_configs.iter().any(|c| c.subvolume == "/home")
        || (!topology.home_btrfs && topology.btrfs_root && !snapper_configs.is_empty());

    let local_backups_dir = default_backups_dir();
    let local_backups_count = list_local_config_backups(&local_backups_dir).len();

    if !topology.btrfs_root {
        notes.push(
            "La raíz '/' no usa Btrfs; los snapshots de sistema snapper no aplican, pero los backups XDG locales están activos."
                .to_string(),
        );
    } else {
        if topology.layout == "flat-subvol" {
            notes.push(
                "Layout Btrfs plano (subvol=/@); el rollback seguro recomendado es 'undochange' (snapper rollback nativo requiere .snapshots por defecto)."
                    .to_string(),
            );
        }
        if !home_covered_by_snapper {
            notes.push(
                "El subvolumen /home no está cubierto por snapper ('root' solo cubre '/'); ~/.config/nimbo/ se respalda en ~/.local/state/nimbo/backups/."
                    .to_string(),
            );
        }
        if snapper_available && !writable_without_sudo {
            notes.push(format!(
                "Usuario '{user}' no figura en ALLOW_USERS de '{selected_config}'; las acciones mutantes de snapper deben ejecutarse manualmente con sudo."
            ));
        }
    }

    SnapshotStatusReport {
        topology,
        snapshot_tool,
        snapper_available,
        snapper_configs,
        selected_config,
        home_covered_by_snapper,
        allow_users,
        writable_without_sudo,
        local_backups_dir,
        local_backups_count,
        notes,
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SnapshotCreateOutcome {
    pub ok: bool,
    pub dry_run: bool,
    pub created: bool,
    pub config: String,
    pub snap_type: String,
    pub pre_number: Option<u64>,
    pub cleanup: String,
    pub description: String,
    pub important: bool,
    pub id: Option<u64>,
    pub command: String,
}

impl SnapshotCreateOutcome {
    pub fn to_json(&self) -> String {
        let pre_json = self
            .pre_number
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".to_string());
        let id_json = self
            .id
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"ok\":{},\"dry_run\":{},\"created\":{},\"config\":\"{}\",\"type\":\"{}\",\"pre_number\":{},\"cleanup\":\"{}\",\"description\":\"{}\",\"important\":{},\"id\":{},\"command\":\"{}\"}}",
            self.ok,
            self.dry_run,
            self.created,
            json_escape(&self.config),
            json_escape(&self.snap_type),
            pre_json,
            json_escape(&self.cleanup),
            json_escape(&self.description),
            self.important,
            id_json,
            json_escape(&self.command),
        )
    }
}

pub fn create_snapper_snapshot(
    config: &str,
    snap_type: &str,
    pre_number: Option<u64>,
    cleanup: &str,
    description: &str,
    important: bool,
    dry_run: bool,
) -> Result<SnapshotCreateOutcome, String> {
    if !is_valid_snapper_config(config) {
        return Err(format!("Configuración snapper inválida: '{config}'"));
    }
    if !matches!(snap_type, "single" | "pre" | "post") {
        return Err(format!(
            "Tipo de snapshot inválido: '{snap_type}'. Permitidos: single, pre, post."
        ));
    }
    if snap_type == "post" && pre_number.is_none() {
        return Err("Un snapshot '--type post' requiere '--pre <ID>'.".to_string());
    }
    if snap_type != "post" && pre_number.is_some() {
        return Err("'--pre <ID>' solo es válido junto a '--type post'.".to_string());
    }
    if !matches!(cleanup, "number" | "timeline" | "empty-pre-post" | "none") {
        return Err(format!(
            "Algoritmo de limpieza inválido: '{cleanup}'. Permitidos: number, timeline, empty-pre-post, none."
        ));
    }
    let clean_desc = validate_description(description)?;
    let userdata = if important {
        "nimbo=true,important=yes"
    } else {
        "nimbo=true"
    };

    let mut args: Vec<String> = vec![
        "--config".to_string(),
        config.to_string(),
        "create".to_string(),
        "--print-number".to_string(),
        "--type".to_string(),
        snap_type.to_string(),
    ];
    if let Some(pre) = pre_number {
        args.push("--pre-number".to_string());
        args.push(pre.to_string());
    }
    if cleanup != "none" {
        args.push("--cleanup-algorithm".to_string());
        args.push(cleanup.to_string());
    }
    args.push("--description".to_string());
    args.push(clean_desc.clone());
    args.push("--userdata".to_string());
    args.push(userdata.to_string());

    let command_disp = format!("snapper {}", args.join(" "));
    if dry_run {
        return Ok(SnapshotCreateOutcome {
            ok: true,
            dry_run: true,
            created: false,
            config: config.to_string(),
            snap_type: snap_type.to_string(),
            pre_number,
            cleanup: cleanup.to_string(),
            description: clean_desc,
            important,
            id: None,
            command: command_disp,
        });
    }

    if !which_exists("snapper") {
        return Err("No se encontró 'snapper' en PATH.".to_string());
    }
    let arg_refs: Vec<&str> = args.iter().map(String::as_str).collect();
    let stdout = run_snapper_args(&arg_refs).map_err(|err| {
        format!("{err}. Si requiere permisos elevados ejecuta manualmente: sudo {command_disp}")
    })?;
    let id = stdout
        .trim()
        .lines()
        .last()
        .and_then(|l| l.trim().parse::<u64>().ok())
        .ok_or_else(|| {
            format!(
                "snapper creó el snapshot pero no devolvió un ID numérico válido ('{}').",
                stdout.trim()
            )
        })?;

    Ok(SnapshotCreateOutcome {
        ok: true,
        dry_run: false,
        created: true,
        config: config.to_string(),
        snap_type: snap_type.to_string(),
        pre_number,
        cleanup: cleanup.to_string(),
        description: clean_desc,
        important,
        id: Some(id),
        command: command_disp,
    })
}

pub fn create_pre_update_snapshot(
    config: &str,
    dry_run: bool,
) -> Result<SnapshotCreateOutcome, String> {
    create_snapper_snapshot(config, "pre", None, "number", "nimbo: pre-update", false, dry_run)
}

pub fn create_post_update_snapshot(
    config: &str,
    pre_id: u64,
    dry_run: bool,
) -> Result<SnapshotCreateOutcome, String> {
    create_snapper_snapshot(
        config,
        "post",
        Some(pre_id),
        "number",
        "nimbo: post-update",
        false,
        dry_run,
    )
}

pub fn diff_snapper_snapshots(
    config: &str,
    id1: u64,
    id2: u64,
    entries_limit: usize,
) -> Result<SnapperDiffSummary, String> {
    if !is_valid_snapper_config(config) {
        return Err(format!("Configuración snapper inválida: '{config}'"));
    }
    if id1 == id2 {
        return Err("Se requieren dos IDs distintos para comparar snapshots.".to_string());
    }
    if !which_exists("snapper") {
        return Err("No se encontró 'snapper' en PATH.".to_string());
    }
    let range = format!("{id1}..{id2}");
    let raw = run_snapper_args(&["--config", config, "status", &range])?;
    let limit_opt = if entries_limit == 0 {
        None
    } else {
        Some(entries_limit)
    };
    Ok(parse_snapper_status_lines(&raw, limit_opt))
}

#[derive(Debug, Clone)]
pub struct SnapshotRollbackOutcome {
    pub ok: bool,
    pub dry_run: bool,
    pub requires_confirm: bool,
    pub executed: bool,
    pub config: String,
    pub target_id: u64,
    pub mode: String,
    pub layout: String,
    pub safety_snapshot_id: Option<u64>,
    pub new_snapshot_id: Option<u64>,
    pub diff: SnapperDiffSummary,
    pub warnings: Vec<String>,
    pub command: String,
}

impl SnapshotRollbackOutcome {
    pub fn to_json(&self) -> String {
        let safety_json = self
            .safety_snapshot_id
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".to_string());
        let new_json = self
            .new_snapshot_id
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".to_string());
        let warn_json = self
            .warnings
            .iter()
            .map(|w| format!("\"{}\"", json_escape(w)))
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"ok\":{},\"dry_run\":{},\"requires_confirm\":{},\"executed\":{},\"config\":\"{}\",\"target_id\":{},\"mode\":\"{}\",\"layout\":\"{}\",\"safety_snapshot_id\":{},\"new_snapshot_id\":{},\"diff\":{},\"warnings\":[{}],\"command\":\"{}\"}}",
            self.ok,
            self.dry_run,
            self.requires_confirm,
            self.executed,
            json_escape(&self.config),
            self.target_id,
            json_escape(&self.mode),
            json_escape(&self.layout),
            safety_json,
            new_json,
            self.diff.to_json(),
            warn_json,
            json_escape(&self.command),
        )
    }
}

pub fn rollback_snapper_snapshot(
    config: &str,
    target_id: u64,
    mode_arg: &str,
    dry_run: bool,
    confirm: bool,
) -> Result<SnapshotRollbackOutcome, String> {
    if target_id == 0 {
        return Err("El ID 0 representa el estado actual ('current'); indica un snapshot >= 1.".to_string());
    }
    if !is_valid_snapper_config(config) {
        return Err(format!("Configuración snapper inválida: '{config}'"));
    }
    if !matches!(mode_arg, "auto" | "undochange" | "native") {
        return Err(format!(
            "Modo de rollback inválido: '{mode_arg}'. Permitidos: auto, undochange, native."
        ));
    }

    let topology = detect_btrfs_topology();
    if !topology.btrfs_root {
        return Err("La raíz '/' no es Btrfs; rollback snapper no soportado.".to_string());
    }

    let records = list_snapper_snapshots(config, false, None)?;
    if !records.iter().any(|r| r.number == target_id) {
        return Err(format!(
            "No existe el snapshot #{target_id} en la configuración '{config}'."
        ));
    }

    let resolved_mode = if mode_arg == "auto" {
        topology.recommended_rollback_mode
    } else {
        mode_arg
    };

    let mut warnings = Vec::new();
    if resolved_mode == "native" && topology.layout == "flat-subvol" {
        warnings.push(
            "Advertencia: el sistema monta '/' con subvol=/@ explícito; 'snapper rollback' nativo puede requerir ajuste de subvol en fstab/bootloader. Usa '--mode undochange' para revertir archivos en el subvolumen activo."
                .to_string(),
        );
    }

    let diff = diff_snapper_snapshots(config, target_id, 0, 50)?;
    let command = if resolved_mode == "native" {
        format!("snapper --config {config} rollback --print-number {target_id}")
    } else {
        format!("snapper --config {config} undochange {target_id}..0")
    };

    if dry_run || !confirm {
        return Ok(SnapshotRollbackOutcome {
            ok: true,
            dry_run,
            requires_confirm: !dry_run,
            executed: false,
            config: config.to_string(),
            target_id,
            mode: resolved_mode.to_string(),
            layout: topology.layout.to_string(),
            safety_snapshot_id: None,
            new_snapshot_id: None,
            diff,
            warnings,
            command,
        });
    }

    let safety = create_snapper_snapshot(
        config,
        "single",
        None,
        "number",
        &format!("nimbo: pre-rollback -> #{target_id}"),
        true,
        false,
    )?;

    let mut new_snapshot_id = None;
    if resolved_mode == "native" {
        let id_str = target_id.to_string();
        let out = run_snapper_args(&["--config", config, "rollback", "--print-number", &id_str])
            .map_err(|err| {
                format!("{err}. Si requiere permisos elevados ejecuta manualmente: sudo {command}")
            })?;
        new_snapshot_id = out
            .trim()
            .lines()
            .last()
            .and_then(|l| l.trim().parse::<u64>().ok());
    } else {
        let range = format!("{target_id}..0");
        run_snapper_args(&["--config", config, "undochange", &range]).map_err(|err| {
            format!("{err}. Si requiere permisos elevados ejecuta manualmente: sudo {command}")
        })?;
    }

    Ok(SnapshotRollbackOutcome {
        ok: true,
        dry_run: false,
        requires_confirm: false,
        executed: true,
        config: config.to_string(),
        target_id,
        mode: resolved_mode.to_string(),
        layout: topology.layout.to_string(),
        safety_snapshot_id: safety.id,
        new_snapshot_id,
        diff,
        warnings,
        command,
    })
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LocalBackupInfo {
    pub id: String,
    pub path: PathBuf,
    pub created_at: u64,
    pub reason: String,
    pub has_nimbo_conf: bool,
    pub has_hypr_user_lua: bool,
    pub git_head: Option<String>,
}

impl LocalBackupInfo {
    pub fn to_json(&self) -> String {
        let git_json = self
            .git_head
            .as_ref()
            .map(|s| format!("\"{}\"", json_escape(s)))
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"id\":\"{}\",\"path\":\"{}\",\"created_at\":{},\"reason\":\"{}\",\"has_nimbo_conf\":{},\"has_hypr_user_lua\":{},\"git_head\":{}}}",
            json_escape(&self.id),
            json_escape(&self.path.to_string_lossy()),
            self.created_at,
            json_escape(&self.reason),
            self.has_nimbo_conf,
            self.has_hypr_user_lua,
            git_json,
        )
    }
}

pub fn default_backups_dir() -> PathBuf {
    theme::state_nimbo_dir().join("backups")
}

pub fn is_valid_backup_id(id: &str) -> bool {
    !id.is_empty()
        && id.len() <= 128
        && !id.contains("..")
        && id
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_' || b == b'.')
}

fn sanitize_reason_slug(reason: &str) -> String {
    let slug: String = reason
        .trim()
        .chars()
        .map(|c| {
            if c.is_ascii_alphanumeric() || c == '-' || c == '_' {
                c.to_ascii_lowercase()
            } else {
                '-'
            }
        })
        .collect();
    let trimmed = slug.trim_matches('-');
    if trimmed.is_empty() {
        "manual".to_string()
    } else {
        trimmed.chars().take(32).collect()
    }
}

pub fn create_local_config_backup(
    backups_dir: &Path,
    nimbo_conf: &Path,
    hypr_user_lua: &Path,
    reason: &str,
    git_head: Option<&str>,
) -> Result<LocalBackupInfo, String> {
    fs::create_dir_all(backups_dir)
        .map_err(|e| format!("Error creando {}: {e}", backups_dir.display()))?;
    let _ = fs::set_permissions(backups_dir, fs::Permissions::from_mode(0o700));

    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default();
    let secs = now.as_secs();
    let millis = now.subsec_millis();
    let slug = sanitize_reason_slug(reason);

    let mut attempt = 0u32;
    let (backup_id, backup_dir) = loop {
        let cand_id = if attempt == 0 {
            format!("{secs}-{millis:03}-{slug}")
        } else {
            format!("{secs}-{millis:03}-{attempt}-{slug}")
        };
        let cand_dir = backups_dir.join(&cand_id);
        if !cand_dir.exists() {
            break (cand_id, cand_dir);
        }
        attempt += 1;
    };

    fs::create_dir_all(&backup_dir)
        .map_err(|e| format!("Error creando {}: {e}", backup_dir.display()))?;

    let has_nimbo_conf = if let Ok(bytes) = fs::read(nimbo_conf) {
        theme::write_atomic_synced(&backup_dir.join("nimbo.conf"), &bytes)?;
        true
    } else {
        false
    };

    let has_hypr_user_lua = if let Ok(bytes) = fs::read(hypr_user_lua) {
        theme::write_atomic_synced(&backup_dir.join("hypr-user.lua"), &bytes)?;
        true
    } else {
        false
    };

    let git_json = git_head
        .map(|s| format!("\"{}\"", json_escape(s)))
        .unwrap_or_else(|| "null".to_string());
    let meta_json = format!(
        "{{\"id\":\"{}\",\"created_at\":{},\"reason\":\"{}\",\"has_nimbo_conf\":{},\"has_hypr_user_lua\":{},\"git_head\":{}}}\n",
        json_escape(&backup_id),
        secs,
        json_escape(reason),
        has_nimbo_conf,
        has_hypr_user_lua,
        git_json,
    );
    theme::write_atomic_synced(&backup_dir.join("meta.json"), meta_json.as_bytes())?;

    prune_old_local_backups(backups_dir, MAX_LOCAL_BACKUPS);

    Ok(LocalBackupInfo {
        id: backup_id,
        path: backup_dir,
        created_at: secs,
        reason: reason.to_string(),
        has_nimbo_conf,
        has_hypr_user_lua,
        git_head: git_head.map(str::to_string),
    })
}

fn read_local_backup_info(dir: &Path) -> Option<LocalBackupInfo> {
    if !dir.is_dir() {
        return None;
    }
    let dir_name = dir.file_name()?.to_str()?.to_string();
    if !is_valid_backup_id(&dir_name) {
        return None;
    }

    let meta_path = dir.join("meta.json");
    if let Ok(raw) = fs::read_to_string(&meta_path)
        && let Ok(val) = parse_json(&raw)
    {
        let created_at = val
            .get("created_at")
            .and_then(JsonValue::as_f64)
            .filter(|n| n.is_finite() && *n >= 0.0)
            .map(|n| n as u64)
            .unwrap_or(0);
        let reason = val
            .get("reason")
            .and_then(JsonValue::as_str)
            .unwrap_or("backup")
            .to_string();
        let has_nimbo_conf = dir.join("nimbo.conf").is_file();
        let has_hypr_user_lua = dir.join("hypr-user.lua").is_file();
        let git_head = val
            .get("git_head")
            .and_then(JsonValue::as_str)
            .map(str::to_string);
        return Some(LocalBackupInfo {
            id: dir_name,
            path: dir.to_path_buf(),
            created_at,
            reason,
            has_nimbo_conf,
            has_hypr_user_lua,
            git_head,
        });
    }

    let has_nimbo_conf = dir.join("nimbo.conf").is_file();
    let has_hypr_user_lua = dir.join("hypr-user.lua").is_file();
    if !has_nimbo_conf && !has_hypr_user_lua {
        return None;
    }
    let created_at = dir_name
        .split('-')
        .next()
        .and_then(|s| s.parse::<u64>().ok())
        .unwrap_or(0);
    Some(LocalBackupInfo {
        id: dir_name,
        path: dir.to_path_buf(),
        created_at,
        reason: "legacy".to_string(),
        has_nimbo_conf,
        has_hypr_user_lua,
        git_head: None,
    })
}

pub fn list_local_config_backups(backups_dir: &Path) -> Vec<LocalBackupInfo> {
    let Ok(entries) = fs::read_dir(backups_dir) else {
        return Vec::new();
    };
    let mut items: Vec<LocalBackupInfo> = entries
        .flatten()
        .filter_map(|e| read_local_backup_info(&e.path()))
        .collect();
    items.sort_by(|a, b| b.created_at.cmp(&a.created_at).then_with(|| b.id.cmp(&a.id)));
    items
}

pub fn prune_old_local_backups(backups_dir: &Path, keep_max: usize) {
    let backups = list_local_config_backups(backups_dir);
    if backups.len() <= keep_max {
        return;
    }
    for old in &backups[keep_max..] {
        let _ = fs::remove_dir_all(&old.path);
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LocalRestoreOutcome {
    pub ok: bool,
    pub dry_run: bool,
    pub requires_confirm: bool,
    pub restored: bool,
    pub backup_id: String,
    pub pre_restore_backup_id: Option<String>,
    pub restored_files: Vec<String>,
    pub materialized_erofs: bool,
}

impl LocalRestoreOutcome {
    pub fn to_json(&self) -> String {
        let pre_json = self
            .pre_restore_backup_id
            .as_ref()
            .map(|s| format!("\"{}\"", json_escape(s)))
            .unwrap_or_else(|| "null".to_string());
        let files_json = self
            .restored_files
            .iter()
            .map(|f| format!("\"{}\"", json_escape(f)))
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"ok\":{},\"dry_run\":{},\"requires_confirm\":{},\"restored\":{},\"backup_id\":\"{}\",\"pre_restore_backup_id\":{},\"restored_files\":[{}],\"materialized_erofs\":{}}}",
            self.ok,
            self.dry_run,
            self.requires_confirm,
            self.restored,
            json_escape(&self.backup_id),
            pre_json,
            files_json,
            self.materialized_erofs,
        )
    }
}

pub fn restore_local_config_backup(
    backups_dir: &Path,
    backup_id: &str,
    nimbo_conf: &Path,
    hypr_user_lua: &Path,
    dry_run: bool,
    confirm: bool,
) -> Result<LocalRestoreOutcome, String> {
    if !is_valid_backup_id(backup_id) {
        return Err(format!("ID de respaldo local inválido: '{backup_id}'"));
    }
    let backup_dir = backups_dir.join(backup_id);
    if !backup_dir.is_dir() {
        return Err(format!(
            "No existe el respaldo local '{backup_id}' en {}",
            backups_dir.display()
        ));
    }

    let bak_nimbo = backup_dir.join("nimbo.conf");
    let bak_hypr = backup_dir.join("hypr-user.lua");
    let mut planned = Vec::new();
    if bak_nimbo.is_file() {
        planned.push(nimbo_conf.to_string_lossy().into_owned());
    }
    if bak_hypr.is_file() {
        planned.push(hypr_user_lua.to_string_lossy().into_owned());
    }
    if planned.is_empty() {
        return Err(format!(
            "El respaldo '{backup_id}' no contiene archivos nimbo.conf ni hypr-user.lua."
        ));
    }

    if dry_run || !confirm {
        return Ok(LocalRestoreOutcome {
            ok: true,
            dry_run,
            requires_confirm: !dry_run,
            restored: false,
            backup_id: backup_id.to_string(),
            pre_restore_backup_id: None,
            restored_files: planned,
            materialized_erofs: false,
        });
    }

    let _lock = theme::acquire_config_lock(&theme::lock_path_for_target(nimbo_conf))?;
    let pre = create_local_config_backup(
        backups_dir,
        nimbo_conf,
        hypr_user_lua,
        "pre-restore",
        None,
    )?;

    let mut materialized_erofs = false;
    let mut restored_files = Vec::new();

    if bak_nimbo.is_file() {
        let bytes = fs::read(&bak_nimbo)
            .map_err(|e| format!("Error leyendo {}: {e}", bak_nimbo.display()))?;
        materialized_erofs |= theme::write_file_erofs_safe(nimbo_conf, &bytes)?;
        restored_files.push(nimbo_conf.to_string_lossy().into_owned());
    }
    if bak_hypr.is_file() {
        let bytes = fs::read(&bak_hypr)
            .map_err(|e| format!("Error leyendo {}: {e}", bak_hypr.display()))?;
        materialized_erofs |= theme::write_file_erofs_safe(hypr_user_lua, &bytes)?;
        restored_files.push(hypr_user_lua.to_string_lossy().into_owned());
    }

    Ok(LocalRestoreOutcome {
        ok: true,
        dry_run: false,
        requires_confirm: false,
        restored: true,
        backup_id: backup_id.to_string(),
        pre_restore_backup_id: Some(pre.id),
        restored_files,
        materialized_erofs,
    })
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SnapshotCliArgs {
    pub sub: String,
    pub config: Option<String>,
    pub description: Option<String>,
    pub snap_type: String,
    pub pre_number: Option<u64>,
    pub cleanup: String,
    pub important: bool,
    pub nimbo_only: bool,
    pub limit: usize,
    pub mode: String,
    pub dry_run: bool,
    pub confirm: bool,
    pub no_reload: bool,
    pub pos: Vec<String>,
}

pub fn parse_snapshot_args(sub_args: &[String]) -> Result<SnapshotCliArgs, String> {
    let mut config: Option<String> = None;
    let mut description: Option<String> = None;
    let mut snap_type = "single".to_string();
    let mut pre_number: Option<u64> = None;
    let mut cleanup = "number".to_string();
    let mut important = false;
    let mut nimbo_only = false;
    let mut limit: usize = 20;
    let mut mode = "auto".to_string();
    let mut dry_run = false;
    let mut confirm = false;
    let mut no_reload = false;
    let mut pos: Vec<String> = Vec::new();

    let mut i = 0usize;
    while i < sub_args.len() {
        let arg = sub_args[i].as_str();
        match arg {
            "--help" | "-h" => pos.push("help".to_string()),
            "--dry-run" => dry_run = true,
            "--confirm" | "--yes" => confirm = true,
            "--no-reload" => no_reload = true,
            "--important" => important = true,
            "--nimbo-only" => nimbo_only = true,
            "--config" | "-c" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err(format!("Se esperaba un nombre de configuración tras '{arg}'"));
                };
                config = Some(v.clone());
                i += 2;
                continue;
            }
            "--description" | "-d" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err(format!("Se esperaba una descripción tras '{arg}'"));
                };
                description = Some(v.clone());
                i += 2;
                continue;
            }
            "--type" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba single|pre|post tras '--type'".to_string());
                };
                snap_type = v.to_ascii_lowercase();
                i += 2;
                continue;
            }
            "--pre" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba un entero positivo tras '--pre'".to_string());
                };
                let parsed = v
                    .parse::<u64>()
                    .map_err(|_| format!("ID inválido tras '--pre': '{v}'"))?;
                pre_number = Some(parsed);
                i += 2;
                continue;
            }
            "--cleanup" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba algoritmo tras '--cleanup'".to_string());
                };
                cleanup = v.to_ascii_lowercase();
                i += 2;
                continue;
            }
            "--limit" | "-n" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err(format!("Se esperaba un entero tras '{arg}'"));
                };
                limit = v
                    .parse::<usize>()
                    .map_err(|_| format!("Límite inválido '{v}' tras '{arg}'"))?;
                i += 2;
                continue;
            }
            "--mode" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba auto|undochange|native tras '--mode'".to_string());
                };
                mode = v.to_ascii_lowercase();
                i += 2;
                continue;
            }
            other => {
                if let Some(v) = other.strip_prefix("--config=") {
                    config = Some(v.to_string());
                } else if let Some(v) = other.strip_prefix("--description=") {
                    description = Some(v.to_string());
                } else if let Some(v) = other.strip_prefix("--type=") {
                    snap_type = v.to_ascii_lowercase();
                } else if let Some(v) = other.strip_prefix("--pre=") {
                    pre_number = Some(
                        v.parse::<u64>()
                            .map_err(|_| format!("ID inválido en '--pre=': '{v}'"))?,
                    );
                } else if let Some(v) = other.strip_prefix("--cleanup=") {
                    cleanup = v.to_ascii_lowercase();
                } else if let Some(v) = other.strip_prefix("--limit=") {
                    limit = v
                        .parse::<usize>()
                        .map_err(|_| format!("Límite inválido en '--limit=': '{v}'"))?;
                } else if let Some(v) = other.strip_prefix("--mode=") {
                    mode = v.to_ascii_lowercase();
                } else if other.starts_with('-') {
                    return Err(format!("Opción desconocida para snapshot: '{other}'"));
                } else {
                    pos.push(other.to_string());
                }
            }
        }
        i += 1;
    }

    let sub = if pos.is_empty() {
        "status".to_string()
    } else {
        pos.remove(0)
    };

    Ok(SnapshotCliArgs {
        sub,
        config,
        description,
        snap_type,
        pre_number,
        cleanup,
        important,
        nimbo_only,
        limit,
        mode,
        dry_run,
        confirm,
        no_reload,
        pos,
    })
}

fn exit_snapshot_err(json: bool, msg: &str) -> ! {
    if json {
        println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(msg));
    } else {
        eprintln!("{msg}");
    }
    std::process::exit(1);
}

fn active_config_paths(root: &Path) -> (PathBuf, PathBuf) {
    let cfg_paths = theme::ConfigPaths::for_repo(root);
    let hypr_user_lua = theme::config_nimbo_dir().join("hypr-user.lua");
    (cfg_paths.user_conf, hypr_user_lua)
}

pub fn run_snapshot_cli(root: &Path, cli: &SnapshotCliArgs, json: bool) {
    let default_cfg = cli.config.as_deref().unwrap_or(DEFAULT_SNAPPER_CONFIG);

    match cli.sub.as_str() {
        "status" => {
            let report = collect_snapshot_status(cli.config.as_deref());
            if json {
                println!("{}", report.to_json());
                return;
            }
            println!("=== NIMBO BTRFS / SNAPPER STATUS ===");
            println!(
                "  Raíz '/' Btrfs       : {} (layout={}, subvol={})",
                if report.topology.btrfs_root { "sí" } else { "no" },
                report.topology.layout,
                report.topology.root_subvol.as_deref().unwrap_or("-")
            );
            println!(
                "  /home Btrfs          : {} (subvol={}, cubierto por snapper: {})",
                if report.topology.home_btrfs { "sí" } else { "no" },
                report.topology.home_subvol.as_deref().unwrap_or("-"),
                if report.home_covered_by_snapper { "sí" } else { "no" }
            );
            println!(
                "  Herramienta          : {} (config={}, rollback recomendado={})",
                report.snapshot_tool,
                report.selected_config,
                report.topology.recommended_rollback_mode
            );
            println!(
                "  Sin sudo (ALLOW_USER): {}",
                if report.writable_without_sudo { "sí" } else { "no" }
            );
            println!(
                "  Backups locales XDG  : {} ({} guardados)",
                report.local_backups_dir.display(),
                report.local_backups_count
            );
            for note in &report.notes {
                println!("  * {note}");
            }
        }
        "list" | "ls" => match list_snapper_snapshots(default_cfg, cli.nimbo_only, Some(cli.limit)) {
            Ok(records) => {
                if json {
                    let items = records
                        .iter()
                        .map(SnapperRecord::to_json)
                        .collect::<Vec<_>>()
                        .join(",");
                    println!(
                        "{{\"ok\":true,\"config\":\"{}\",\"nimbo_only\":{},\"count\":{},\"snapshots\":[{}]}}",
                        json_escape(default_cfg),
                        cli.nimbo_only,
                        records.len(),
                        items
                    );
                } else {
                    println!(
                        "=== SNAPSHOTS SNAPPER (config={}, {} mostrados) ===",
                        default_cfg,
                        records.len()
                    );
                    for r in &records {
                        let tag = if r.is_nimbo { "[nimbo]" } else { "       " };
                        println!(
                            "  {:>5} | {:<6} | {:<19} | {} | {}",
                            r.number, r.snap_type, r.date, tag, r.description
                        );
                    }
                }
            }
            Err(e) => exit_snapshot_err(json, &e),
        },
        "create" => {
            let pos_desc = if !cli.pos.is_empty() {
                Some(cli.pos.join(" "))
            } else {
                None
            };
            let desc = cli
                .description
                .as_deref()
                .or(pos_desc.as_deref())
                .unwrap_or("nimbo: manual snapshot");
            match create_snapper_snapshot(
                default_cfg,
                &cli.snap_type,
                cli.pre_number,
                &cli.cleanup,
                desc,
                cli.important,
                cli.dry_run,
            ) {
                Ok(out) => {
                    if json {
                        println!("{}", out.to_json());
                    } else if out.dry_run {
                        println!("[DRY-RUN] Snapshot planeado: {}", out.command);
                    } else {
                        println!(
                            "Snapshot #{} creado en '{}' (tipo={}, descripción='{}').",
                            out.id.unwrap_or(0),
                            out.config,
                            out.snap_type,
                            out.description
                        );
                    }
                }
                Err(e) => exit_snapshot_err(json, &e),
            }
        }
        "diff" | "changes" => {
            let Some(id1_s) = cli.pos.first() else {
                exit_snapshot_err(json, "Uso: nimbo snapshot diff <id1> [id2] [--limit N] [--json]");
            };
            let id1 = id1_s
                .parse::<u64>()
                .unwrap_or_else(|_| exit_snapshot_err(json, &format!("ID1 inválido: '{id1_s}'")));
            let id2 = if let Some(id2_s) = cli.pos.get(1) {
                id2_s
                    .parse::<u64>()
                    .unwrap_or_else(|_| exit_snapshot_err(json, &format!("ID2 inválido: '{id2_s}'")))
            } else {
                0
            };
            match diff_snapper_snapshots(default_cfg, id1, id2, cli.limit) {
                Ok(diff) => {
                    if json {
                        println!(
                            "{{\"ok\":true,\"config\":\"{}\",\"from\":{},\"to\":{},\"diff\":{}}}",
                            json_escape(default_cfg),
                            id1,
                            id2,
                            diff.to_json()
                        );
                    } else {
                        println!(
                            "=== DIFF SNAPPER {}..{} (config={}): total={} (+{}, -{}, ~{}, meta={}) ===",
                            id1, id2, default_cfg, diff.total, diff.added, diff.removed, diff.modified, diff.metadata
                        );
                        for ent in &diff.entries {
                            println!("  {:<8} [{}] {}", ent.flags, ent.kind, ent.path);
                        }
                    }
                }
                Err(e) => exit_snapshot_err(json, &e),
            }
        }
        "rollback" | "restore" => {
            let Some(id_s) = cli.pos.first() else {
                exit_snapshot_err(
                    json,
                    "Uso: nimbo snapshot rollback <id> [--mode auto|undochange|native] [--confirm|--dry-run] [--json]",
                );
            };
            let target_id = id_s
                .parse::<u64>()
                .unwrap_or_else(|_| exit_snapshot_err(json, &format!("ID inválido: '{id_s}'")));
            match rollback_snapper_snapshot(
                default_cfg,
                target_id,
                &cli.mode,
                cli.dry_run,
                cli.confirm,
            ) {
                Ok(out) => {
                    if json {
                        println!("{}", out.to_json());
                    } else if out.dry_run {
                        println!(
                            "[DRY-RUN] Rollback a #{} (modo={}, layout={}, archivos afectados={}):",
                            out.target_id, out.mode, out.layout, out.diff.total
                        );
                        println!("  Comando: {}", out.command);
                        for w in &out.warnings {
                            println!("  ! {w}");
                        }
                    } else if out.requires_confirm {
                        println!(
                            "[PREVIEW] Rollback hacia #{} afectará {} rutas (+{}, -{}, ~{}, meta={}) usando modo '{}'.",
                            out.target_id,
                            out.diff.total,
                            out.diff.added,
                            out.diff.removed,
                            out.diff.modified,
                            out.diff.metadata,
                            out.mode
                        );
                        for w in &out.warnings {
                            println!("  ! {w}");
                        }
                        println!(
                            "  Para ejecutar realmente con snapshot de seguridad previo, re-ejecuta con --confirm."
                        );
                    } else {
                        println!(
                            "Rollback hacia #{} completado (modo={}, snapshot seguridad=#{}).",
                            out.target_id,
                            out.mode,
                            out.safety_snapshot_id.unwrap_or(0)
                        );
                    }
                }
                Err(e) => exit_snapshot_err(json, &e),
            }
        }
        "backups" | "backup" => {
            let action = cli.pos.first().map(String::as_str).unwrap_or("list");
            let backups_dir = default_backups_dir();
            match action {
                "list" | "ls" => {
                    let list = list_local_config_backups(&backups_dir);
                    if json {
                        let arr = list
                            .iter()
                            .map(LocalBackupInfo::to_json)
                            .collect::<Vec<_>>()
                            .join(",");
                        println!(
                            "{{\"ok\":true,\"backups_dir\":\"{}\",\"count\":{},\"backups\":[{}]}}",
                            json_escape(&backups_dir.to_string_lossy()),
                            list.len(),
                            arr
                        );
                    } else {
                        println!(
                            "=== BACKUPS LOCALES DE CONFIGURACIÓN ({}) ===",
                            backups_dir.display()
                        );
                        if list.is_empty() {
                            println!("  (sin respaldos registrados)");
                        }
                        for b in &list {
                            println!(
                                "  {} | reason={} | nimbo.conf={} | hypr-user.lua={}",
                                b.id, b.reason, b.has_nimbo_conf, b.has_hypr_user_lua
                            );
                        }
                    }
                }
                "restore" => {
                    let Some(bak_id) = cli.pos.get(1) else {
                        exit_snapshot_err(
                            json,
                            "Uso: nimbo snapshot backups restore <id> [--confirm|--dry-run] [--json]",
                        );
                    };
                    let (nimbo_conf, hypr_user) = active_config_paths(root);
                    match restore_local_config_backup(
                        &backups_dir,
                        bak_id,
                        &nimbo_conf,
                        &hypr_user,
                        cli.dry_run,
                        cli.confirm,
                    ) {
                        Ok(out) => {
                            if out.restored && !cli.no_reload {
                                theme::notify_quickshell_reload(root);
                            }
                            if json {
                                println!("{}", out.to_json());
                            } else if out.dry_run || out.requires_confirm {
                                println!(
                                    "[PREVIEW] Restaurar backup local '{}' sobre: {}",
                                    out.backup_id,
                                    out.restored_files.join(", ")
                                );
                                if out.requires_confirm {
                                    println!("  Añade --confirm para aplicar la restauración.");
                                }
                            } else {
                                println!(
                                    "Backup local '{}' restaurado (respaldo previo: {}).",
                                    out.backup_id,
                                    out.pre_restore_backup_id.as_deref().unwrap_or("-")
                                );
                            }
                        }
                        Err(e) => exit_snapshot_err(json, &e),
                    }
                }
                other => exit_snapshot_err(
                    json,
                    &format!("Subcomando de backups desconocido: '{other}'. Usa list o restore <id>."),
                ),
            }
        }
        "help" => {
            println!("Subcomandos de nimbo snapshot:");
            println!("  nimbo snapshot status [-c <config>] [--json]");
            println!("  nimbo snapshot list [--nimbo-only] [--limit N] [-c <config>] [--json]");
            println!("  nimbo snapshot create [-d <desc>] [--type single|pre|post] [--pre ID] [--cleanup algo] [--important] [--dry-run] [--json]");
            println!("  nimbo snapshot diff <id1> [id2] [--limit N] [-c <config>] [--json]");
            println!("  nimbo snapshot rollback <id> [--mode auto|undochange|native] [--confirm|--dry-run] [-c <config>] [--json]");
            println!("  nimbo snapshot backups [list|restore <id>] [--confirm|--dry-run] [--json]");
        }
        other => exit_snapshot_err(
            json,
            &format!("Subcomando de snapshot desconocido: '{other}'. Usa status, list, create, diff, rollback o backups."),
        ),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::symlink;

    fn make_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = std::env::temp_dir().join(format!(
            "nimbo-snap-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).expect("create temp dir");
        dir
    }

    #[test]
    fn test_parse_btrfs_topology_flat_default_and_non_btrfs() {
        let flat = "/dev/nvme0n1p2 / btrfs rw,noatime,subvol=/@ 0 0\n\
                    /dev/nvme0n1p2 /home btrfs rw,noatime,subvol=/@home 0 0\n";
        let t_flat = parse_btrfs_topology_from_mounts(flat);
        assert!(t_flat.btrfs_root);
        assert_eq!(t_flat.root_subvol.as_deref(), Some("/@"));
        assert!(t_flat.home_btrfs);
        assert_eq!(t_flat.home_subvol.as_deref(), Some("/@home"));
        assert_eq!(t_flat.layout, "flat-subvol");
        assert_eq!(t_flat.recommended_rollback_mode, "undochange");

        let default_sub = "/dev/sda2 / btrfs rw,subvol=/@/.snapshots/42/snapshot 0 0\n";
        let t_def = parse_btrfs_topology_from_mounts(default_sub);
        assert!(t_def.btrfs_root);
        assert_eq!(t_def.layout, "snapper-default-subvol");
        assert_eq!(t_def.recommended_rollback_mode, "native");

        let ext4 = "/dev/sda1 / ext4 rw,relatime 0 0\n/dev/sdb1 /home btrfs rw,subvol=/@home 0 0\n";
        let t_ext = parse_btrfs_topology_from_mounts(ext4);
        assert!(!t_ext.btrfs_root);
        assert_eq!(t_ext.layout, "non-btrfs");
        assert_eq!(t_ext.recommended_rollback_mode, "unsupported");
    }

    #[test]
    fn test_parse_snapper_json_configs_list_allow_users_and_status() {
        let cfgs_raw = r#"{"configs":[{"config":"root","subvolume":"/"},{"config":"home","subvolume":"/home"}]}"#;
        let cfgs = parse_snapper_configs_json(cfgs_raw).expect("configs ok");
        assert_eq!(cfgs.len(), 2);
        assert_eq!(cfgs[0].config, "root");
        assert_eq!(cfgs[1].subvolume, "/home");

        let list_raw = r#"{
          "root": [
            {"number": 0, "type": "single", "pre-number": null, "date": "", "user": "root", "cleanup": "", "description": "current", "userdata": null},
            {"number": 1235, "type": "pre", "pre-number": null, "date": "2026-11-20 12:49:15", "user": "bob", "cleanup": "number", "description": "pacman -Syu", "userdata": {"nimbo": "true"}},
            {"number": 1236, "type": "post", "pre-number": 1235, "date": "2026-11-20 12:49:20", "user": "bob", "cleanup": "number", "description": "nimbo: post-update", "userdata": "important=yes"}
          ]
        }"#;
        let recs = parse_snapper_list_json(list_raw, "root").expect("list ok");
        assert_eq!(recs.len(), 3);
        assert!(!recs[0].is_nimbo);
        assert!(recs[1].is_nimbo);
        assert_eq!(recs[2].pre_number, Some(1235));
        assert!(recs[2].is_nimbo);
        assert_eq!(
            recs[2].userdata.get("important").map(String::as_str),
            Some("yes")
        );

        let get_cfg_raw = r#"{"ALLOW_USERS":"bob, alice","SUBVOLUME":"/"}"#;
        assert_eq!(
            parse_snapper_allow_users_json(get_cfg_raw),
            vec!["bob", "alice"]
        );

        let status_raw = "+..... /etc/new.conf\n-..... /usr/bin/old tool\nc..... /etc/nimbo.conf\n.p.... /var/log/a.log\n";
        let diff = parse_snapper_status_lines(status_raw, Some(2));
        assert_eq!(diff.added, 1);
        assert_eq!(diff.removed, 1);
        assert_eq!(diff.modified, 1);
        assert_eq!(diff.metadata, 1);
        assert_eq!(diff.total, 4);
        assert_eq!(diff.entries.len(), 2);
        assert_eq!(diff.entries[1].path, "/usr/bin/old tool");
    }

    #[test]
    fn test_snapshot_validation_rejects_unsafe_inputs() {
        assert!(is_valid_snapper_config("root"));
        assert!(is_valid_snapper_config("home_cfg-1"));
        assert!(!is_valid_snapper_config(""));
        assert!(!is_valid_snapper_config("../etc"));
        assert!(!is_valid_snapper_config("root;rm"));

        assert_eq!(
            validate_description("  ").unwrap(),
            "nimbo: manual snapshot"
        );
        assert!(validate_description("line1\nline2").is_err());
        assert!(validate_description("bad\0nul").is_err());

        // post requiere --pre, single rechaza --pre, rollback rechaza 0
        assert!(create_snapper_snapshot("root", "post", None, "number", "x", false, true).is_err());
        assert!(create_snapper_snapshot("root", "single", Some(1), "number", "x", false, true).is_err());
        assert!(rollback_snapper_snapshot("root", 0, "auto", true, false).is_err());

        let parsed = parse_snapshot_args(&[
            "create".into(),
            "-c".into(),
            "root".into(),
            "--type".into(),
            "pre".into(),
            "-d".into(),
            "antes de editar".into(),
            "--important".into(),
            "--dry-run".into(),
        ])
        .expect("parse create ok");
        assert_eq!(parsed.sub, "create");
        assert_eq!(parsed.config.as_deref(), Some("root"));
        assert_eq!(parsed.snap_type, "pre");
        assert!(parsed.important);
        assert!(parsed.dry_run);
        assert!(!parsed.no_reload);

        let parsed_pos = parse_snapshot_args(&[
            "create".into(),
            "antes".into(),
            "de".into(),
            "tema".into(),
            "--no-reload".into(),
        ])
        .expect("parse positional desc and no-reload ok");
        assert_eq!(parsed_pos.sub, "create");
        assert!(parsed_pos.no_reload);
        assert_eq!(parsed_pos.pos, vec!["antes", "de", "tema"]);
        assert_eq!(parsed_pos.pos.join(" "), "antes de tema");
    }

    #[test]
    fn test_local_config_backup_prune_preview_and_erofs_safe_restore() {
        let dir = make_temp_dir("local-backups");
        let backups_dir = dir.join("backups");
        let repo_dots = dir.join("repo/dots/nimbo");
        let cfg_dir = dir.join("home_cfg/nimbo");
        fs::create_dir_all(&repo_dots).unwrap();
        fs::create_dir_all(&cfg_dir).unwrap();

        let real_conf = repo_dots.join("nimbo.conf");
        fs::write(&real_conf, "appearance {\n    theme = dark\n}\n").unwrap();
        let sym_conf = cfg_dir.join("nimbo.conf");
        symlink(&real_conf, &sym_conf).unwrap();

        let hypr_lua = cfg_dir.join("hypr-user.lua");
        fs::write(&hypr_lua, "-- user lua v1\n").unwrap();

        // 1. Crear 22 backups -> debe podar a MAX_LOCAL_BACKUPS (20)
        let mut first_id = String::new();
        for i in 0..22 {
            let info = create_local_config_backup(
                &backups_dir,
                &sym_conf,
                &hypr_lua,
                &format!("step-{i}"),
                Some("abc1234"),
            )
            .expect("backup ok");
            if i == 0 {
                first_id = info.id;
            }
        }
        let listed = list_local_config_backups(&backups_dir);
        assert_eq!(listed.len(), MAX_LOCAL_BACKUPS);
        assert!(!listed.iter().any(|b| b.id == first_id));

        let latest_id = listed[0].id.clone();

        // Mutar archivos actuales después del backup
        fs::write(&real_conf, "appearance {\n    theme = light\n}\n").unwrap();
        fs::write(&hypr_lua, "-- modified v2\n").unwrap();

        // 2. Preview sin --confirm no restaura nada
        let prev = restore_local_config_backup(
            &backups_dir,
            &latest_id,
            &sym_conf,
            &hypr_lua,
            false,
            false,
        )
        .expect("preview ok");
        assert!(prev.requires_confirm);
        assert!(!prev.restored);
        assert!(fs::read_to_string(&real_conf).unwrap().contains("theme = light"));

        // 3. Restore con --confirm preserva symlink escribible y crea backup pre-restore
        let rest = restore_local_config_backup(
            &backups_dir,
            &latest_id,
            &sym_conf,
            &hypr_lua,
            false,
            true,
        )
        .expect("restore ok");
        assert!(rest.restored);
        assert!(!rest.materialized_erofs);
        assert!(rest.pre_restore_backup_id.is_some());
        assert!(
            fs::symlink_metadata(&sym_conf)
                .unwrap()
                .file_type()
                .is_symlink()
        );
        assert!(fs::read_to_string(&real_conf).unwrap().contains("theme = dark"));
        assert_eq!(fs::read_to_string(&hypr_lua).unwrap(), "-- user lua v1\n");

        // 4. Restore sobre symlink read-only (simulado /nix/store) materializa archivo regular escribible
        let ro_dir = dir.join("ro_store");
        fs::create_dir_all(&ro_dir).unwrap();
        let ro_conf = ro_dir.join("nimbo.conf");
        fs::write(&ro_conf, "appearance {\n    theme = light\n}\n").unwrap();
        fs::set_permissions(&ro_conf, fs::Permissions::from_mode(0o444)).unwrap();
        fs::set_permissions(&ro_dir, fs::Permissions::from_mode(0o555)).unwrap();
        let ro_link = dir.join("nix_cfg/nimbo.conf");
        fs::create_dir_all(ro_link.parent().unwrap()).unwrap();
        symlink(&ro_conf, &ro_link).unwrap();

        let ro_rest = restore_local_config_backup(
            &backups_dir,
            &latest_id,
            &ro_link,
            &hypr_lua,
            false,
            true,
        );
        let _ = fs::set_permissions(&ro_dir, fs::Permissions::from_mode(0o755));
        let _ = fs::set_permissions(&ro_conf, fs::Permissions::from_mode(0o644));
        let ro_out = ro_rest.expect("erofs materialize restore ok");
        assert!(ro_out.materialized_erofs);
        assert!(
            !fs::symlink_metadata(&ro_link)
                .unwrap()
                .file_type()
                .is_symlink()
        );
        assert!(fs::read_to_string(&ro_link).unwrap().contains("theme = dark"));

        // 5. Path traversal en backup_id rechazado
        assert!(
            restore_local_config_backup(&backups_dir, "../etc", &sym_conf, &hypr_lua, false, true)
                .is_err()
        );

        let _ = fs::remove_dir_all(&dir);
    }
}
