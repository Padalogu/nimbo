use std::env;
use std::fs;
use std::io::{Read, Write};
use std::os::unix::fs::{MetadataExt, OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::thread;
use std::time::{Duration, Instant};

use crate::codec::json_escape;
use crate::theme;
use crate::wallpaper;

pub const DEFAULT_HOOK_TIMEOUT_MS: u64 = 5_000;
pub const MIN_HOOK_TIMEOUT_MS: u64 = 100;
pub const MAX_HOOK_TIMEOUT_MS: u64 = 60_000;
const MAX_HOOK_CAPTURE_BYTES: usize = 64 * 1024;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum HookEvent {
    ThemeSet,
    WallpaperSet,
    PostUpdate,
}

impl HookEvent {
    pub const ALL: &'static [HookEvent] = &[
        HookEvent::ThemeSet,
        HookEvent::WallpaperSet,
        HookEvent::PostUpdate,
    ];

    pub fn as_str(self) -> &'static str {
        match self {
            Self::ThemeSet => "theme-set",
            Self::WallpaperSet => "wallpaper-set",
            Self::PostUpdate => "post-update",
        }
    }

    pub fn drop_in_dir_name(self) -> &'static str {
        match self {
            Self::ThemeSet => "theme-set.d",
            Self::WallpaperSet => "wallpaper-set.d",
            Self::PostUpdate => "post-update.d",
        }
    }

    pub fn description(self) -> &'static str {
        match self {
            Self::ThemeSet => "Se ejecuta tras cambiar tema, polaridad, acento o esquema cromático",
            Self::WallpaperSet => "Se ejecuta tras aplicar un fondo estático o escena Waywallen",
            Self::PostUpdate => "Se ejecuta al concluir la sincronización de nimbo update",
        }
    }

    pub fn parse(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().replace('_', "-").as_str() {
            "theme-set" | "themeset" => Some(Self::ThemeSet),
            "wallpaper-set" | "wallpaperset" | "wall-set" => Some(Self::WallpaperSet),
            "post-update" | "postupdate" => Some(Self::PostUpdate),
            _ => None,
        }
    }
}

pub fn default_hooks_dir() -> PathBuf {
    theme::config_nimbo_dir().join("hooks")
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DiscoveredHook {
    pub event: String,
    pub name: String,
    pub path: PathBuf,
    pub canonical_path: Option<PathBuf>,
    pub status: &'static str, // "ready" | "not_executable" | "world_writable" | "setuid_blocked" | "untrusted_owner" | "invalid_target"
    pub mode: Option<u32>,
    pub executable: bool,
    pub reason: String,
}

impl DiscoveredHook {
    pub fn to_json(&self) -> String {
        let canon_json = self
            .canonical_path
            .as_ref()
            .map(|p| format!("\"{}\"", json_escape(&p.to_string_lossy())))
            .unwrap_or_else(|| "null".to_string());
        let mode_json = self
            .mode
            .map(|m| format!("\"{:04o}\"", m & 0o7777))
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"event\":\"{}\",\"name\":\"{}\",\"path\":\"{}\",\"canonical_path\":{},\"status\":\"{}\",\"mode\":{},\"executable\":{},\"reason\":\"{}\"}}",
            json_escape(&self.event),
            json_escape(&self.name),
            json_escape(&self.path.to_string_lossy()),
            canon_json,
            json_escape(self.status),
            mode_json,
            self.executable,
            json_escape(&self.reason),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct HookExecutionOutcome {
    pub event: String,
    pub name: String,
    pub path: PathBuf,
    pub status: &'static str, // "ok" | "failed" | "timed_out" | "skipped" | "planned"
    pub exit_code: Option<i32>,
    pub timed_out: bool,
    pub duration_ms: u64,
    pub stdout: String,
    pub stderr: String,
    pub reason: String,
}

impl HookExecutionOutcome {
    pub fn to_json(&self) -> String {
        let code_json = self
            .exit_code
            .map(|c| c.to_string())
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"event\":\"{}\",\"name\":\"{}\",\"path\":\"{}\",\"status\":\"{}\",\"exit_code\":{},\"timed_out\":{},\"duration_ms\":{},\"stdout\":\"{}\",\"stderr\":\"{}\",\"reason\":\"{}\"}}",
            json_escape(&self.event),
            json_escape(&self.name),
            json_escape(&self.path.to_string_lossy()),
            json_escape(self.status),
            code_json,
            self.timed_out,
            self.duration_ms,
            json_escape(&self.stdout),
            json_escape(&self.stderr),
            json_escape(&self.reason),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct HookDispatchReport {
    pub event: String,
    pub hooks_dir: PathBuf,
    pub dry_run: bool,
    pub recursion_guarded: bool,
    pub discovered: usize,
    pub executed: usize,
    pub succeeded: usize,
    pub failed: usize,
    pub timed_out: usize,
    pub skipped: usize,
    pub results: Vec<HookExecutionOutcome>,
}

impl HookDispatchReport {
    pub fn empty(event: HookEvent, hooks_dir: PathBuf, dry_run: bool) -> Self {
        Self {
            event: event.as_str().to_string(),
            hooks_dir,
            dry_run,
            recursion_guarded: false,
            discovered: 0,
            executed: 0,
            succeeded: 0,
            failed: 0,
            timed_out: 0,
            skipped: 0,
            results: Vec::new(),
        }
    }

    pub fn to_json(&self) -> String {
        let items = self
            .results
            .iter()
            .map(HookExecutionOutcome::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"ok\":{},\"event\":\"{}\",\"hooks_dir\":\"{}\",\"dry_run\":{},\"recursion_guarded\":{},\"discovered\":{},\"executed\":{},\"succeeded\":{},\"failed\":{},\"timed_out\":{},\"skipped\":{},\"results\":[{}]}}",
            self.failed == 0 && self.timed_out == 0,
            json_escape(&self.event),
            json_escape(&self.hooks_dir.to_string_lossy()),
            self.dry_run,
            self.recursion_guarded,
            self.discovered,
            self.executed,
            self.succeeded,
            self.failed,
            self.timed_out,
            self.skipped,
            items,
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct HookInitOutcome {
    pub ok: bool,
    pub hooks_dir: PathBuf,
    pub dry_run: bool,
    pub created: Vec<PathBuf>,
    pub preserved: Vec<PathBuf>,
}

impl HookInitOutcome {
    pub fn to_json(&self) -> String {
        let created_json = format_path_array(&self.created);
        let preserved_json = format_path_array(&self.preserved);
        format!(
            "{{\"ok\":{},\"hooks_dir\":\"{}\",\"dry_run\":{},\"created\":{},\"preserved\":{}}}",
            self.ok,
            json_escape(&self.hooks_dir.to_string_lossy()),
            self.dry_run,
            created_json,
            preserved_json,
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct HooksCliArgs {
    pub sub: String,
    pub target: Option<String>,
    pub drop_in: Option<String>,
    pub force: bool,
    pub dry_run: bool,
    pub timeout_ms: u64,
}

pub fn parse_hooks_args(sub_args: &[String]) -> Result<HooksCliArgs, String> {
    let mut force = false;
    let mut dry_run = false;
    let mut drop_in: Option<String> = None;
    let mut event_flag: Option<String> = None;
    let mut timeout_ms = DEFAULT_HOOK_TIMEOUT_MS;
    let mut pos: Vec<&str> = Vec::new();

    let mut i = 0usize;
    while i < sub_args.len() {
        let arg = sub_args[i].as_str();
        match arg {
            "--force" => {
                force = true;
                i += 1;
            }
            "--dry-run" | "--check" => {
                dry_run = true;
                i += 1;
            }
            "--drop-in" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba un nombre de script tras '--drop-in'".to_string());
                };
                drop_in = Some(validate_drop_in_name(v)?);
                i += 2;
            }
            "--event" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba nombre de evento tras '--event'".to_string());
                };
                event_flag = Some(v.clone());
                i += 2;
            }
            "--timeout-ms" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba un entero (ms) tras '--timeout-ms'".to_string());
                };
                timeout_ms = parse_timeout_ms(v)?;
                i += 2;
            }
            "--help" | "-h" | "help" => {
                pos.push("help");
                i += 1;
            }
            other => {
                if let Some(v) = other.strip_prefix("--drop-in=") {
                    drop_in = Some(validate_drop_in_name(v)?);
                    i += 1;
                } else if let Some(v) = other.strip_prefix("--event=") {
                    event_flag = Some(v.to_string());
                    i += 1;
                } else if let Some(v) = other.strip_prefix("--timeout-ms=") {
                    timeout_ms = parse_timeout_ms(v)?;
                    i += 1;
                } else if other.starts_with('-') {
                    return Err(format!("Opción desconocida para hooks: '{other}'"));
                } else {
                    pos.push(other);
                    i += 1;
                }
            }
        }
    }

    let sub = pos.first().copied().unwrap_or("status").to_string();
    let target = event_flag.or_else(|| pos.get(1).map(|s| (*s).to_string()));
    Ok(HooksCliArgs {
        sub,
        target,
        drop_in,
        force,
        dry_run,
        timeout_ms,
    })
}

fn parse_timeout_ms(raw: &str) -> Result<u64, String> {
    let parsed = raw
        .trim()
        .parse::<u64>()
        .map_err(|_| format!("Timeout inválido '{raw}' (usa entero entre {MIN_HOOK_TIMEOUT_MS} y {MAX_HOOK_TIMEOUT_MS} ms)"))?;
    if !(MIN_HOOK_TIMEOUT_MS..=MAX_HOOK_TIMEOUT_MS).contains(&parsed) {
        return Err(format!(
            "Timeout fuera de rango '{parsed}ms' (permitido: {MIN_HOOK_TIMEOUT_MS}..={MAX_HOOK_TIMEOUT_MS} ms)"
        ));
    }
    Ok(parsed)
}

pub fn validate_drop_in_name(raw: &str) -> Result<String, String> {
    let clean = raw.trim();
    if clean.is_empty() || clean.len() > 64 {
        return Err("Nombre de --drop-in inválido (longitud 1..=64)".to_string());
    }
    if clean.contains('/') || clean.contains('\\') || clean.contains("..") {
        return Err(format!("Nombre de --drop-in inseguro: '{raw}'"));
    }
    let bytes = clean.as_bytes();
    if !bytes[0].is_ascii_alphanumeric() {
        return Err(format!(
            "El nombre de --drop-in debe comenzar con letra o dígito: '{raw}'"
        ));
    }
    if !bytes[1..]
        .iter()
        .all(|b| b.is_ascii_alphanumeric() || *b == b'.' || *b == b'_' || *b == b'-')
    {
        return Err(format!(
            "Caracteres inválidos en --drop-in '{raw}' (solo [A-Za-z0-9._-])"
        ));
    }
    Ok(clean.to_string())
}

fn current_euid() -> Option<u32> {
    let raw = fs::read_to_string("/proc/self/status").ok()?;
    for line in raw.lines() {
        if let Some(rest) = line.strip_prefix("Uid:") {
            let mut parts = rest.split_whitespace();
            let _ruid = parts.next()?;
            let euid_str = parts.next()?;
            return euid_str.parse::<u32>().ok();
        }
    }
    None
}

fn is_ignored_drop_in_name(name: &str) -> bool {
    name.starts_with('.')
        || name.ends_with('~')
        || name.ends_with(".bak")
        || name.ends_with(".disabled")
        || name.ends_with(".sample")
        || name.ends_with(".orig")
        || name.ends_with(".tmp")
}

fn inspect_hook_candidate(
    parent_dir: &Path,
    event: HookEvent,
    name: String,
    path: PathBuf,
    euid: Option<u32>,
) -> DiscoveredHook {
    let event_name = event.as_str().to_string();

    if fs::symlink_metadata(&path).is_err() {
        return DiscoveredHook {
            event: event_name,
            name,
            path,
            canonical_path: None,
            status: "invalid_target",
            mode: None,
            executable: false,
            reason: "No se pudo leer metadata del hook".to_string(),
        };
    }

    let Ok(canon_path) = fs::canonicalize(&path) else {
        return DiscoveredHook {
            event: event_name,
            name,
            path,
            canonical_path: None,
            status: "invalid_target",
            mode: None,
            executable: false,
            reason: "Enlace roto o destino inexistente".to_string(),
        };
    };

    let Ok(meta) = fs::metadata(&canon_path) else {
        return DiscoveredHook {
            event: event_name,
            name,
            path,
            canonical_path: Some(canon_path),
            status: "invalid_target",
            mode: None,
            executable: false,
            reason: "No se pudo consultar metadata del destino".to_string(),
        };
    };

    if !meta.is_file() {
        return DiscoveredHook {
            event: event_name,
            name,
            path,
            canonical_path: Some(canon_path),
            status: "invalid_target",
            mode: Some(meta.mode()),
            executable: false,
            reason: "El destino del hook no es un archivo regular".to_string(),
        };
    }

    let mode = meta.mode();
    let uid = meta.uid();
    let executable = (mode & 0o111) != 0;

    if (mode & 0o6000) != 0 {
        return DiscoveredHook {
            event: event_name,
            name,
            path,
            canonical_path: Some(canon_path),
            status: "setuid_blocked",
            mode: Some(mode),
            executable,
            reason: "Bits setuid/setgid prohibidos en hooks de usuario".to_string(),
        };
    }

    if (mode & 0o002) != 0 {
        return DiscoveredHook {
            event: event_name,
            name,
            path,
            canonical_path: Some(canon_path),
            status: "world_writable",
            mode: Some(mode),
            executable,
            reason: "Archivo escribible por cualquiera (o+w); ejecuta chmod 755".to_string(),
        };
    }

    if let Ok(dir_meta) = fs::metadata(parent_dir) {
        let dir_mode = dir_meta.mode();
        if (dir_mode & 0o002) != 0 && (dir_mode & 0o1000) == 0 {
            return DiscoveredHook {
                event: event_name,
                name,
                path,
                canonical_path: Some(canon_path),
                status: "world_writable",
                mode: Some(mode),
                executable,
                reason: format!(
                    "Directorio contenedor {} escribible por cualquiera (o+w)",
                    parent_dir.display()
                ),
            };
        }
    }

    if let Some(my_uid) = euid
        && uid != my_uid
        && uid != 0
    {
        return DiscoveredHook {
            event: event_name,
            name,
            path,
            canonical_path: Some(canon_path),
            status: "untrusted_owner",
            mode: Some(mode),
            executable,
            reason: format!("Propietario UID {uid} distinto al usuario actual ({my_uid})"),
        };
    }

    if !executable {
        return DiscoveredHook {
            event: event_name,
            name,
            path,
            canonical_path: Some(canon_path),
            status: "not_executable",
            mode: Some(mode),
            executable: false,
            reason: "Falta permiso de ejecución (+x); usa chmod +x".to_string(),
        };
    }

    DiscoveredHook {
        event: event_name,
        name,
        path,
        canonical_path: Some(canon_path),
        status: "ready",
        mode: Some(mode),
        executable: true,
        reason: "Listo y verificado".to_string(),
    }
}

pub fn discover_hooks_for_event(hooks_dir: &Path, event: HookEvent) -> Vec<DiscoveredHook> {
    let mut found = Vec::new();
    let euid = current_euid();

    let direct_path = hooks_dir.join(event.as_str());
    if let Ok(meta) = fs::symlink_metadata(&direct_path)
        && !meta.file_type().is_dir()
    {
        found.push(inspect_hook_candidate(
            hooks_dir,
            event,
            event.as_str().to_string(),
            direct_path,
            euid,
        ));
    }

    let drop_in_dir = hooks_dir.join(event.drop_in_dir_name());
    if let Ok(entries) = fs::read_dir(&drop_in_dir) {
        let mut candidates: Vec<(String, PathBuf)> = Vec::new();
        for entry in entries.flatten() {
            let fname = entry.file_name();
            let Some(name) = fname.to_str() else {
                continue;
            };
            if is_ignored_drop_in_name(name) {
                continue;
            }
            let p = entry.path();
            if fs::symlink_metadata(&p).is_ok_and(|m| m.file_type().is_dir()) {
                continue;
            }
            if fs::metadata(&p).is_ok_and(|m| m.is_dir()) {
                continue;
            }
            candidates.push((format!("{}/{}", event.drop_in_dir_name(), name), p));
        }
        candidates.sort_by(|a, b| a.0.cmp(&b.0));
        for (disp_name, p) in candidates {
            found.push(inspect_hook_candidate(
                &drop_in_dir,
                event,
                disp_name,
                p,
                euid,
            ));
        }
    }

    found
}

pub fn build_hook_env(
    repo_root: &Path,
    event: HookEvent,
    extras: &[(&str, String)],
) -> Vec<(String, String)> {
    let cfg = theme::load_nimbo_config(repo_root);
    let pal = wallpaper::palette_for_config(repo_root);

    let mut vars = vec![
        ("NIMBO_HOOK_ACTIVE".to_string(), "1".to_string()),
        ("NIMBO_HOOK_EVENT".to_string(), event.as_str().to_string()),
        (
            "NIMBO_REPO_ROOT".to_string(),
            repo_root.to_string_lossy().into_owned(),
        ),
        (
            "NIMBO_CONFIG_DIR".to_string(),
            theme::config_nimbo_dir().to_string_lossy().into_owned(),
        ),
        (
            "NIMBO_STATE_DIR".to_string(),
            theme::state_nimbo_dir().to_string_lossy().into_owned(),
        ),
        ("NIMBO_THEME".to_string(), cfg.theme),
        ("NIMBO_COLOR_SCHEME".to_string(), cfg.color_scheme),
        (
            "NIMBO_DYNAMIC_COLORS".to_string(),
            if cfg.dynamic_colors { "true" } else { "false" }.to_string(),
        ),
        ("NIMBO_ACCENT".to_string(), pal.accent_hex),
        ("NIMBO_PRIMARY".to_string(), pal.primary_hex),
        ("NIMBO_WALLPAPER".to_string(), cfg.wallpaper),
    ];

    for (k, v) in extras {
        if let Some(pos) = vars.iter().position(|(existing, _)| existing == k) {
            vars[pos].1 = v.clone();
        } else {
            vars.push(((*k).to_string(), v.clone()));
        }
    }

    vars
}

fn spawn_capped_reader<R: Read + Send + 'static>(pipe: Option<R>) -> Option<thread::JoinHandle<Vec<u8>>> {
    pipe.map(|reader| {
        thread::spawn(move || {
            let mut buf = Vec::new();
            let _ = reader
                .take(MAX_HOOK_CAPTURE_BYTES as u64)
                .read_to_end(&mut buf);
            buf
        })
    })
}

fn trim_captured_bytes(bytes: &[u8]) -> String {
    String::from_utf8_lossy(bytes).trim().to_string()
}

fn run_single_hook(
    hook: &DiscoveredHook,
    event: HookEvent,
    env_vars: &[(String, String)],
    timeout_ms: u64,
) -> HookExecutionOutcome {
    let Some(ref canon_path) = hook.canonical_path else {
        return HookExecutionOutcome {
            event: event.as_str().to_string(),
            name: hook.name.clone(),
            path: hook.path.clone(),
            status: "skipped",
            exit_code: None,
            timed_out: false,
            duration_ms: 0,
            stdout: String::new(),
            stderr: String::new(),
            reason: hook.reason.clone(),
        };
    };

    let started = Instant::now();
    let mut cmd = Command::new(canon_path);
    cmd.arg(event.as_str())
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    for (k, v) in env_vars {
        cmd.env(k, v);
    }

    let mut child = match cmd.spawn() {
        Ok(c) => c,
        Err(e) => {
            return HookExecutionOutcome {
                event: event.as_str().to_string(),
                name: hook.name.clone(),
                path: hook.path.clone(),
                status: "failed",
                exit_code: None,
                timed_out: false,
                duration_ms: started.elapsed().as_millis() as u64,
                stdout: String::new(),
                stderr: String::new(),
                reason: format!("Error lanzando hook: {e}"),
            };
        }
    };

    let stdout_handle = spawn_capped_reader(child.stdout.take());
    let stderr_handle = spawn_capped_reader(child.stderr.take());

    let deadline = started + Duration::from_millis(timeout_ms.max(MIN_HOOK_TIMEOUT_MS));
    let mut exit_status = None;
    let mut timed_out = false;

    loop {
        match child.try_wait() {
            Ok(Some(st)) => {
                exit_status = Some(st);
                break;
            }
            Ok(None) => {
                if Instant::now() >= deadline {
                    timed_out = true;
                    let _ = child.kill();
                    let _ = child.wait();
                    break;
                }
                thread::sleep(Duration::from_millis(15));
            }
            Err(e) => {
                let _ = child.kill();
                let _ = child.wait();
                return HookExecutionOutcome {
                    event: event.as_str().to_string(),
                    name: hook.name.clone(),
                    path: hook.path.clone(),
                    status: "failed",
                    exit_code: None,
                    timed_out: false,
                    duration_ms: started.elapsed().as_millis() as u64,
                    stdout: String::new(),
                    stderr: String::new(),
                    reason: format!("Error esperando hook: {e}"),
                };
            }
        }
    }

    let duration_ms = started.elapsed().as_millis() as u64;
    if timed_out {
        // No hacer .join() bloqueante ante un timeout por si el hook dejó descendientes con el FD abierto.
        return HookExecutionOutcome {
            event: event.as_str().to_string(),
            name: hook.name.clone(),
            path: hook.path.clone(),
            status: "timed_out",
            exit_code: None,
            timed_out: true,
            duration_ms,
            stdout: String::new(),
            stderr: String::new(),
            reason: format!("Hook superó el timeout de {timeout_ms}ms y fue terminado"),
        };
    }

    let stdout = stdout_handle
        .and_then(|h| h.join().ok())
        .map(|b| trim_captured_bytes(&b))
        .unwrap_or_default();
    let stderr = stderr_handle
        .and_then(|h| h.join().ok())
        .map(|b| trim_captured_bytes(&b))
        .unwrap_or_default();

    let exit_code = exit_status.and_then(|s| s.code());
    let ok = exit_status.is_some_and(|s| s.success());
    HookExecutionOutcome {
        event: event.as_str().to_string(),
        name: hook.name.clone(),
        path: hook.path.clone(),
        status: if ok { "ok" } else { "failed" },
        exit_code,
        timed_out: false,
        duration_ms,
        stdout,
        stderr,
        reason: if ok {
            "Completado (exit 0)".to_string()
        } else {
            format!(
                "Terminó con código {}",
                exit_code.map_or_else(|| "señal".to_string(), |c| c.to_string())
            )
        },
    }
}

pub fn run_event_hooks_in(
    hooks_dir: &Path,
    repo_root: &Path,
    event: HookEvent,
    extras: &[(&str, String)],
    dry_run: bool,
    timeout_ms: u64,
) -> HookDispatchReport {
    let mut report = HookDispatchReport::empty(event, hooks_dir.to_path_buf(), dry_run);
    if env::var_os("NIMBO_HOOK_ACTIVE").is_some() {
        report.recursion_guarded = true;
        return report;
    }

    let discovered = discover_hooks_for_event(hooks_dir, event);
    report.discovered = discovered.len();
    if discovered.is_empty() {
        return report;
    }

    let env_vars = if !dry_run && discovered.iter().any(|h| h.status == "ready") {
        build_hook_env(repo_root, event, extras)
    } else {
        Vec::new()
    };

    for h in discovered {
        if h.status != "ready" {
            report.skipped += 1;
            report.results.push(HookExecutionOutcome {
                event: h.event,
                name: h.name,
                path: h.path,
                status: "skipped",
                exit_code: None,
                timed_out: false,
                duration_ms: 0,
                stdout: String::new(),
                stderr: String::new(),
                reason: format!("[{}] {}", h.status, h.reason),
            });
            continue;
        }

        if dry_run {
            report.results.push(HookExecutionOutcome {
                event: h.event,
                name: h.name,
                path: h.path,
                status: "planned",
                exit_code: None,
                timed_out: false,
                duration_ms: 0,
                stdout: String::new(),
                stderr: String::new(),
                reason: format!("Se ejecutaría con timeout {timeout_ms}ms"),
            });
            continue;
        }

        let outcome = run_single_hook(&h, event, &env_vars, timeout_ms);
        report.executed += 1;
        match outcome.status {
            "ok" => report.succeeded += 1,
            "timed_out" => report.timed_out += 1,
            _ => report.failed += 1,
        }
        report.results.push(outcome);
    }

    report
}

pub fn dispatch_side_effect_hooks(
    repo_root: &Path,
    event: HookEvent,
    extras: &[(&str, String)],
) -> HookDispatchReport {
    #[cfg(test)]
    {
        let _ = extras;
        HookDispatchReport::empty(event, repo_root.join(".hooks-disabled-in-tests"), false)
    }
    #[cfg(not(test))]
    {
        run_event_hooks_in(
            &default_hooks_dir(),
            repo_root,
            event,
            extras,
            false,
            DEFAULT_HOOK_TIMEOUT_MS,
        )
    }
}

pub fn format_side_effect_summary(report: &HookDispatchReport) -> Option<String> {
    if report.executed == 0 && report.skipped == 0 {
        return None;
    }
    if report.failed == 0 && report.timed_out == 0 {
        if report.executed > 0 {
            Some(format!(
                "Hooks '{}': {}/{} ejecutados OK",
                report.event, report.succeeded, report.executed
            ))
        } else {
            None
        }
    } else {
        Some(format!(
            "Hooks '{}': ok={}, fallos={}, timeout={} (la operación principal continuó)",
            report.event, report.succeeded, report.failed, report.timed_out
        ))
    }
}

fn write_atomic_executable(target_path: &Path, bytes: &[u8]) -> Result<(), String> {
    if let Some(parent) = target_path.parent()
        && !parent.as_os_str().is_empty()
    {
        fs::create_dir_all(parent)
            .map_err(|e| format!("Error creando {}: {e}", parent.display()))?;
    }
    let tmp_path = PathBuf::from(format!(
        "{}.tmp.{}",
        target_path.display(),
        std::process::id()
    ));
    let mut file = fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o755)
        .open(&tmp_path)
        .map_err(|e| format!("Error creando {}: {e}", tmp_path.display()))?;
    let _ = file.set_permissions(fs::Permissions::from_mode(0o755));
    if let Err(e) = file.write_all(bytes).and_then(|()| file.sync_all()) {
        let _ = fs::remove_file(&tmp_path);
        return Err(format!("Error escribiendo {}: {e}", tmp_path.display()));
    }
    drop(file);
    if let Err(e) = fs::rename(&tmp_path, target_path) {
        let _ = fs::remove_file(&tmp_path);
        return Err(format!(
            "Error instalando {}: {e}",
            target_path.display()
        ));
    }
    Ok(())
}

fn render_hook_template(event: HookEvent) -> String {
    match event {
        HookEvent::ThemeSet => r##"#!/usr/bin/env bash
set -euo pipefail

# Hook de Nimbo: theme-set
# Invocado tras aplicar un cambio de tema, acento o esquema cromático.
# Variables disponibles:
#   NIMBO_HOOK_EVENT      = "theme-set"
#   NIMBO_THEME           = "dark" | "light"
#   NIMBO_COLOR_SCHEME    = "custom" | "<curated-id>"
#   NIMBO_DYNAMIC_COLORS  = "true" | "false"
#   NIMBO_ACCENT          = "#RRGGBB"
#   NIMBO_PRIMARY         = "#RRGGBB"
#   NIMBO_WALLPAPER       = "tinta.svg" | "we:<id>" | "<ruta>"
#   NIMBO_THEME_TRIGGER   = "scheme" | "light" | "dark" | "toggle" | "accent" | "sync-apps" | "config"
#   NIMBO_REPO_ROOT, NIMBO_CONFIG_DIR, NIMBO_STATE_DIR

# Ejemplo seguro (descomentar si deseas registrar cambios en ~/.local/state/nimbo/hooks.log):
# printf '%s theme=%s scheme=%s accent=%s\n' "$(date -Iseconds)" "$NIMBO_THEME" "$NIMBO_COLOR_SCHEME" "$NIMBO_ACCENT" >> "${NIMBO_STATE_DIR}/hooks.log"
exit 0
"##
        .to_string(),
        HookEvent::WallpaperSet => r##"#!/usr/bin/env bash
set -euo pipefail

# Hook de Nimbo: wallpaper-set
# Invocado tras aplicar un fondo estático o escena de Wallpaper Engine (waywallen).
# Variables disponibles:
#   NIMBO_HOOK_EVENT        = "wallpaper-set"
#   NIMBO_WALLPAPER_ID      = "<id o ruta aplicada>"
#   NIMBO_WALLPAPER_BACKEND = "static" | "waywallen"
#   NIMBO_THEME             = "dark" | "light"
#   NIMBO_ACCENT            = "#RRGGBB"
#   NIMBO_PRIMARY           = "#RRGGBB"
#   NIMBO_REPO_ROOT, NIMBO_CONFIG_DIR, NIMBO_STATE_DIR

exit 0
"##
        .to_string(),
        HookEvent::PostUpdate => r##"#!/usr/bin/env bash
set -euo pipefail

# Hook de Nimbo: post-update
# Invocado al concluir 'nimbo update' (justo después de sincronizar apps satélite).
# Variables disponibles:
#   NIMBO_HOOK_EVENT           = "post-update"
#   NIMBO_UPDATE_DISTRO        = "<distro_id>"
#   NIMBO_UPDATE_BACKUP_ID     = "<backup_id o vacío>"
#   NIMBO_UPDATE_PRE_SNAPSHOT  = "<snapshot_id o vacío>"
#   NIMBO_UPDATE_GIT_HEAD      = "<short_sha o vacío>"
#   NIMBO_THEME, NIMBO_ACCENT, NIMBO_REPO_ROOT, NIMBO_CONFIG_DIR, NIMBO_STATE_DIR

exit 0
"##
        .to_string(),
    }
}

pub fn init_hooks_in(
    hooks_dir: &Path,
    target: &str,
    drop_in: Option<&str>,
    force: bool,
    dry_run: bool,
) -> Result<HookInitOutcome, String> {
    let norm = target.trim().to_ascii_lowercase();
    let events: Vec<HookEvent> = if norm == "all" || norm == "todos" {
        if drop_in.is_some() {
            return Err("La opción '--drop-in' requiere un evento específico (no 'all').".to_string());
        }
        HookEvent::ALL.to_vec()
    } else if let Some(ev) = HookEvent::parse(&norm) {
        vec![ev]
    } else {
        return Err(format!(
            "Evento de hook desconocido '{target}'. Usa: theme-set, wallpaper-set, post-update o all."
        ));
    };

    let mut created = Vec::new();
    let mut preserved = Vec::new();

    for ev in events {
        let dest = if let Some(drop_name) = drop_in {
            hooks_dir.join(ev.drop_in_dir_name()).join(drop_name)
        } else {
            hooks_dir.join(ev.as_str())
        };
        let exists = fs::symlink_metadata(&dest).is_ok();
        if exists && !force {
            preserved.push(dest);
            continue;
        }
        if !dry_run {
            let content = render_hook_template(ev);
            write_atomic_executable(&dest, content.as_bytes())?;
        }
        created.push(dest);
    }

    Ok(HookInitOutcome {
        ok: true,
        hooks_dir: hooks_dir.to_path_buf(),
        dry_run,
        created,
        preserved,
    })
}

pub fn run_hooks_cli(repo_root: &Path, cli: &HooksCliArgs, json: bool) {
    let hooks_dir = default_hooks_dir();
    match cli.sub.as_str() {
        "list" | "ls" | "status" => {
            let events: Vec<HookEvent> = if let Some(ref t) = cli.target {
                let Some(ev) = HookEvent::parse(t) else {
                    emit_hook_error(
                        json,
                        &format!(
                            "Evento desconocido '{t}'. Usa theme-set, wallpaper-set o post-update."
                        ),
                    );
                };
                vec![ev]
            } else {
                HookEvent::ALL.to_vec()
            };

            let mut all_hooks = Vec::new();
            for ev in &events {
                all_hooks.extend(discover_hooks_for_event(&hooks_dir, *ev));
            }

            if json {
                let hooks_json = all_hooks
                    .iter()
                    .map(DiscoveredHook::to_json)
                    .collect::<Vec<_>>()
                    .join(",");
                let ready_count = all_hooks.iter().filter(|h| h.status == "ready").count();
                let events_json = HookEvent::ALL
                    .iter()
                    .map(|ev| {
                        format!(
                            "{{\"event\":\"{}\",\"description\":\"{}\"}}",
                            ev.as_str(),
                            json_escape(ev.description())
                        )
                    })
                    .collect::<Vec<_>>()
                    .join(",");
                println!(
                    "{{\"ok\":true,\"hooks_dir\":\"{}\",\"hooks_dir_exists\":{},\"ready_count\":{},\"total_count\":{},\"events\":[{}],\"hooks\":[{}]}}",
                    json_escape(&hooks_dir.to_string_lossy()),
                    hooks_dir.is_dir(),
                    ready_count,
                    all_hooks.len(),
                    events_json,
                    hooks_json,
                );
                return;
            }

            println!("=== NIMBO USER HOOKS ({}) ===", hooks_dir.display());
            if all_hooks.is_empty() {
                println!(
                    "  Sin hooks configurados (directorio {}).",
                    if hooks_dir.is_dir() { "vacío" } else { "opcional, no creado aún" }
                );
                println!("  Eventos soportados: theme-set, wallpaper-set, post-update");
                println!("  Inicializa una plantilla: nimbo hooks init theme-set");
                return;
            }
            for h in &all_hooks {
                let mode_str = h
                    .mode
                    .map(|m| format!("{:04o}", m & 0o7777))
                    .unwrap_or_else(|| "----".to_string());
                println!(
                    "  {:<14} | {:<26} | {:<14} | {} | {}",
                    h.event, h.name, h.status, mode_str, h.reason
                );
            }
        }
        "init" => {
            let Some(ref target) = cli.target else {
                emit_hook_error(
                    json,
                    "Uso: nimbo hooks init <theme-set|wallpaper-set|post-update|all> [--drop-in <nombre>] [--force] [--dry-run] [--json]",
                );
            };
            match init_hooks_in(
                &hooks_dir,
                target,
                cli.drop_in.as_deref(),
                cli.force,
                cli.dry_run,
            ) {
                Ok(out) => {
                    if json {
                        println!("{}", out.to_json());
                    } else {
                        let tag = if out.dry_run { "[DRY-RUN] " } else { "" };
                        println!("=== {tag}NIMBO HOOKS INIT ({}) ===", out.hooks_dir.display());
                        for p in &out.created {
                            println!("  [+] plantilla lista : {}", p.display());
                        }
                        for p in &out.preserved {
                            println!("  [=] preservado      : {} (usa --force para sobrescribir)", p.display());
                        }
                    }
                }
                Err(e) => emit_hook_error(json, &e),
            }
        }
        "run" | "test" => {
            let Some(ref raw_ev) = cli.target else {
                emit_hook_error(
                    json,
                    "Uso: nimbo hooks <run|test> <theme-set|wallpaper-set|post-update> [--dry-run] [--timeout-ms <ms>] [--json]",
                );
            };
            let Some(ev) = HookEvent::parse(raw_ev) else {
                emit_hook_error(
                    json,
                    &format!(
                        "Evento desconocido '{raw_ev}'. Usa theme-set, wallpaper-set o post-update."
                    ),
                );
            };
            let mut extras = Vec::new();
            if cli.sub == "test" {
                extras.push(("NIMBO_HOOK_TEST", "1".to_string()));
            }
            let report = run_event_hooks_in(
                &hooks_dir,
                repo_root,
                ev,
                &extras,
                cli.dry_run,
                cli.timeout_ms,
            );
            if json {
                println!("{}", report.to_json());
            } else {
                let tag = if report.dry_run { "[DRY-RUN] " } else { "" };
                println!(
                    "=== {tag}NIMBO HOOKS {} ({}) ===",
                    cli.sub.to_ascii_uppercase(),
                    report.event
                );
                if report.recursion_guarded {
                    println!("  [=] Ejecución omitida por guardia anti-recursión (NIMBO_HOOK_ACTIVE=1).");
                    return;
                }
                if report.results.is_empty() {
                    println!("  Sin hooks definidos para '{}'.", report.event);
                    return;
                }
                for res in &report.results {
                    println!(
                        "  [{:<9}] {:<24} ({} ms) — {}",
                        res.status, res.name, res.duration_ms, res.reason
                    );
                    if !res.stdout.is_empty() {
                        println!("    stdout: {}", res.stdout);
                    }
                    if !res.stderr.is_empty() {
                        println!("    stderr: {}", res.stderr);
                    }
                }
            }
            if report.failed > 0 || report.timed_out > 0 {
                std::process::exit(1);
            }
        }
        "help" | "--help" | "-h" => {
            println!("Subcomandos de nimbo hooks (~/.config/nimbo/hooks):");
            println!("  nimbo hooks status [evento] [--json]               Lista y audita seguridad/permisos de hooks");
            println!("  nimbo hooks list [evento] [--json]                 Alias de status");
            println!("  nimbo hooks init <evento|all> [--drop-in <nombre>] [--force] [--dry-run] [--json]");
            println!("                                                     Crea plantillas ejecutables 0755 seguras");
            println!("  nimbo hooks run <evento> [--dry-run] [--timeout-ms <ms>] [--json]");
            println!("                                                     Ejecuta los hooks listos del evento");
            println!("  nimbo hooks test <evento> [--dry-run] [--timeout-ms <ms>] [--json]");
            println!("                                                     Ejecuta hooks con NIMBO_HOOK_TEST=1");
            println!("  Eventos: theme-set | wallpaper-set | post-update");
        }
        other => emit_hook_error(
            json,
            &format!("Subcomando de hooks desconocido: '{other}'. Usa status, list, init, run o test."),
        ),
    }
}

fn emit_hook_error(json: bool, msg: &str) -> ! {
    if json {
        println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(msg));
    } else {
        eprintln!("{msg}");
    }
    std::process::exit(1);
}

fn format_path_array(paths: &[PathBuf]) -> String {
    let joined = paths
        .iter()
        .map(|p| format!("\"{}\"", json_escape(&p.to_string_lossy())))
        .collect::<Vec<_>>()
        .join(",");
    format!("[{joined}]")
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::symlink;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn unique_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = env::temp_dir().join(format!(
            "nimbo-hooks-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn test_discover_hooks_ordering_and_security_filters() {
        let root = unique_temp_dir("discover");
        let hooks_dir = root.join("hooks");
        let drop_in = hooks_dir.join("theme-set.d");
        fs::create_dir_all(&drop_in).unwrap();
        fs::set_permissions(&hooks_dir, fs::Permissions::from_mode(0o755)).unwrap();
        fs::set_permissions(&drop_in, fs::Permissions::from_mode(0o755)).unwrap();

        let direct = hooks_dir.join("theme-set");
        fs::write(&direct, "#!/bin/sh\nexit 0\n").unwrap();
        fs::set_permissions(&direct, fs::Permissions::from_mode(0o755)).unwrap();

        let h20 = drop_in.join("20-second.sh");
        fs::write(&h20, "#!/bin/sh\nexit 0\n").unwrap();
        fs::set_permissions(&h20, fs::Permissions::from_mode(0o755)).unwrap();

        let h10 = drop_in.join("10-first.sh");
        fs::write(&h10, "#!/bin/sh\nexit 0\n").unwrap();
        fs::set_permissions(&h10, fs::Permissions::from_mode(0o644)).unwrap();

        let h30 = drop_in.join("30-unsafe.sh");
        fs::write(&h30, "#!/bin/sh\nexit 0\n").unwrap();
        fs::set_permissions(&h30, fs::Permissions::from_mode(0o777)).unwrap();

        symlink("/nonexistent/nimbo-missing-hook", drop_in.join("40-broken")).unwrap();

        // Archivos ignorados
        fs::write(drop_in.join(".hidden"), "#!/bin/sh\n").unwrap();
        fs::write(drop_in.join("99-old.disabled"), "#!/bin/sh\n").unwrap();
        fs::write(drop_in.join("99-old.bak"), "#!/bin/sh\n").unwrap();

        let items = discover_hooks_for_event(&hooks_dir, HookEvent::ThemeSet);
        let names: Vec<&str> = items.iter().map(|h| h.name.as_str()).collect();
        assert_eq!(
            names,
            vec![
                "theme-set",
                "theme-set.d/10-first.sh",
                "theme-set.d/20-second.sh",
                "theme-set.d/30-unsafe.sh",
                "theme-set.d/40-broken"
            ]
        );
        assert_eq!(items[0].status, "ready");
        assert_eq!(items[1].status, "not_executable");
        assert_eq!(items[2].status, "ready");
        assert_eq!(items[3].status, "world_writable");
        assert_eq!(items[4].status, "invalid_target");

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_run_hooks_executes_with_env_args_and_skips_unsafe() {
        let root = unique_temp_dir("exec");
        let hooks_dir = root.join("hooks");
        let repo_root = root.join("repo");
        fs::create_dir_all(&hooks_dir).unwrap();
        fs::create_dir_all(&repo_root).unwrap();
        fs::set_permissions(&hooks_dir, fs::Permissions::from_mode(0o755)).unwrap();

        let marker = root.join("env.txt");
        let hook_path = hooks_dir.join("wallpaper-set");
        let script = format!(
            "#!/bin/sh\nprintf 'arg1=%s event=%s active=%s id=%s\\n' \"$1\" \"$NIMBO_HOOK_EVENT\" \"$NIMBO_HOOK_ACTIVE\" \"$NIMBO_WALLPAPER_ID\" > \"{}\"\necho hook_stdout_ok\n",
            marker.display()
        );
        fs::write(&hook_path, script).unwrap();
        fs::set_permissions(&hook_path, fs::Permissions::from_mode(0o755)).unwrap();

        let report = run_event_hooks_in(
            &hooks_dir,
            &repo_root,
            HookEvent::WallpaperSet,
            &[("NIMBO_WALLPAPER_ID", "static:tinta.svg".to_string())],
            false,
            DEFAULT_HOOK_TIMEOUT_MS,
        );
        assert_eq!(report.discovered, 1);
        assert_eq!(report.executed, 1);
        assert_eq!(report.succeeded, 1);
        assert_eq!(report.failed, 0);
        assert_eq!(report.results[0].stdout, "hook_stdout_ok");

        let recorded = fs::read_to_string(&marker).unwrap();
        assert_eq!(
            recorded.trim(),
            "arg1=wallpaper-set event=wallpaper-set active=1 id=static:tinta.svg"
        );

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_hook_timeout_kills_slow_process_without_hanging() {
        let root = unique_temp_dir("timeout");
        let hooks_dir = root.join("hooks");
        let repo_root = root.join("repo");
        fs::create_dir_all(&hooks_dir).unwrap();
        fs::create_dir_all(&repo_root).unwrap();
        fs::set_permissions(&hooks_dir, fs::Permissions::from_mode(0o755)).unwrap();

        let slow = hooks_dir.join("post-update");
        fs::write(&slow, "#!/bin/sh\nsleep 10\n").unwrap();
        fs::set_permissions(&slow, fs::Permissions::from_mode(0o755)).unwrap();

        let start = Instant::now();
        let report = run_event_hooks_in(
            &hooks_dir,
            &repo_root,
            HookEvent::PostUpdate,
            &[],
            false,
            150,
        );
        let elapsed = start.elapsed();

        assert_eq!(report.executed, 1);
        assert_eq!(report.timed_out, 1);
        assert_eq!(report.results[0].status, "timed_out");
        assert!(elapsed < Duration::from_secs(3), "tardó demasiado: {elapsed:?}");

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_init_hooks_is_idempotent_and_validates_drop_in() {
        let root = unique_temp_dir("init");
        let hooks_dir = root.join("hooks");

        let first = init_hooks_in(&hooks_dir, "all", None, false, false).expect("init all");
        assert_eq!(first.created.len(), 3);
        assert!(first.preserved.is_empty());
        for p in &first.created {
            let mode = fs::metadata(p).unwrap().mode();
            assert_eq!(mode & 0o777, 0o755);
        }

        let custom = hooks_dir.join("theme-set");
        fs::write(&custom, "#!/bin/sh\necho custom\n").unwrap();

        let second = init_hooks_in(&hooks_dir, "theme-set", None, false, false).expect("preserve");
        assert!(second.created.is_empty());
        assert_eq!(second.preserved, vec![custom.clone()]);
        assert_eq!(
            fs::read_to_string(&custom).unwrap(),
            "#!/bin/sh\necho custom\n"
        );

        let drop_out =
            init_hooks_in(&hooks_dir, "theme-set", Some("10-notify.sh"), false, false)
                .expect("drop-in");
        assert_eq!(drop_out.created.len(), 1);
        assert!(drop_out.created[0].ends_with("theme-set.d/10-notify.sh"));

        assert!(validate_drop_in_name("../bad").is_err());
        assert!(validate_drop_in_name(".hidden").is_err());
        assert!(init_hooks_in(&hooks_dir, "all", Some("10-x.sh"), false, false).is_err());

        let _ = fs::remove_dir_all(&root);
    }
}
