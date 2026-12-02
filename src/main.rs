mod biometric;
mod caps;
mod codec;
mod completions;
mod greeter;
mod hooks;
mod installer;
mod lifecycle;
mod linker;
mod manifest;
mod monitor;
mod notify_sfx;
mod picker;
mod plugins;
mod schema;
mod snapshot;
mod spectrum;
mod system;
mod theme;
mod thermal;
mod wallpaper;

use std::collections::BTreeSet;
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::SystemTime;

use codec::json_escape;
use manifest::load_manifest;
use snapshot::{detect_btrfs_root, detect_snapshot_tool};
#[cfg(test)]
use snapshot::is_btrfs_root_in_mounts;
use system::{
    DistroFamily, detect_installed_packages, detect_system, native_pkgs_for_family, which_exists,
};
use thermal::read_thermal_snapshot;

fn repo_root() -> PathBuf {
    if let Ok(custom) = env::var("NIMBO_ROOT") {
        return PathBuf::from(custom);
    }
    let exe = env::current_exe().unwrap_or_default();
    if let Some(root) = exe.parent().and_then(|p| p.parent()).and_then(|p| p.parent())
        && root.join("manifests/packages.toml").exists()
    {
        return root.to_path_buf();
    }
    if let Ok(cwd) = env::current_dir()
        && cwd.join("manifests/packages.toml").exists()
    {
        return cwd;
    }
    let nimbo_defaults = linker::expand_home("~/.config/nimbo/defaults.conf");
    if let Ok(canon) = std::fs::canonicalize(&nimbo_defaults)
        && let Some(root) = canon.parent().and_then(|p| p.parent()).and_then(|p| p.parent())
        && root.join("manifests/packages.toml").exists()
    {
        return root.to_path_buf();
    }
    let qs_dir = linker::expand_home("~/.config/quickshell/nimbo");
    if let Ok(canon) = std::fs::canonicalize(&qs_dir)
        && let Some(root) = canon.parent().and_then(|p| p.parent())
        && root.join("manifests/packages.toml").exists()
    {
        return root.to_path_buf();
    }
    let nimbo_conf = linker::expand_home("~/.config/nimbo/nimbo.conf");
    if let Ok(canon) = std::fs::canonicalize(&nimbo_conf)
        && let Some(root) = canon.parent().and_then(|p| p.parent()).and_then(|p| p.parent())
        && root.join("manifests/packages.toml").exists()
    {
        return root.to_path_buf();
    }
    let compile_root = PathBuf::from(env!("CARGO_MANIFEST_DIR"));
    if compile_root.join("manifests/packages.toml").exists() {
        return compile_root;
    }
    env::current_dir().unwrap_or_else(|_| PathBuf::from("."))
}

/// Extrae la bandera global `--json` antes de indexar subcomandos o argumentos posicionales.
fn split_global_json_flag(raw_args: Vec<String>) -> (bool, Vec<String>) {
    let json_flag = raw_args.iter().any(|a| a == "--json");
    let positional = raw_args.into_iter().filter(|a| a != "--json").collect();
    (json_flag, positional)
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct PkgsCliArgs {
    check: bool,
    raw: bool,
    module: Option<String>,
}

fn parse_pkgs_args(sub_args: &[String]) -> PkgsCliArgs {
    let mut raw = false;
    let mut check = false;
    let mut pos: Vec<&str> = Vec::new();
    let mut flag_module: Option<String> = None;

    let mut i = 0;
    while i < sub_args.len() {
        let arg = sub_args[i].as_str();
        match arg {
            "--raw" => raw = true,
            "--check" => check = true,
            "--module" | "-m" => {
                if let Some(m) = sub_args.get(i + 1) {
                    flag_module = Some(m.clone());
                    i += 1;
                } else {
                    eprintln!("Falta el nombre de módulo tras '{arg}'");
                    std::process::exit(1);
                }
            }
            other => {
                if let Some(m) = other.strip_prefix("--module=") {
                    if !m.is_empty() {
                        flag_module = Some(m.to_string());
                    }
                } else {
                    pos.push(other);
                }
            }
        }
        i += 1;
    }

    if pos.first() == Some(&"check") {
        check = true;
        pos.remove(0);
    }

    let module = flag_module.or_else(|| pos.first().map(|s| (*s).to_string()));
    PkgsCliArgs { check, raw, module }
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct ThemeCliArgs {
    explain: bool,
    no_reload: bool,
    no_hooks: bool,
    sub: String,
    val: Option<String>,
}

fn parse_theme_args(sub_args: &[String]) -> ThemeCliArgs {
    let mut explain = false;
    let mut no_reload = false;
    let mut no_hooks = false;
    let mut pos: Vec<&str> = Vec::new();
    for arg in sub_args {
        match arg.as_str() {
            "--explain" => explain = true,
            "--no-reload" => no_reload = true,
            "--no-hooks" => no_hooks = true,
            other => pos.push(other),
        }
    }
    let sub = pos.first().copied().unwrap_or("status").to_string();
    let val = pos.get(1).map(|s| (*s).to_string());
    ThemeCliArgs {
        explain,
        no_reload,
        no_hooks,
        sub,
        val,
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct WallpaperCliArgs {
    no_reload: bool,
    no_hooks: bool,
    sub: String,
    target: Option<String>,
    extra: Option<String>,
}

fn parse_wallpaper_args(sub_args: &[String]) -> WallpaperCliArgs {
    let mut no_reload = false;
    let mut no_hooks = false;
    let mut pos: Vec<&str> = Vec::new();
    for arg in sub_args {
        match arg.as_str() {
            "--no-reload" => no_reload = true,
            "--no-hooks" => no_hooks = true,
            other => pos.push(other),
        }
    }
    let sub = pos.first().copied().unwrap_or("list").to_string();
    let target = pos.get(1).map(|s| (*s).to_string());
    let extra = pos.get(2).map(|s| (*s).to_string());
    WallpaperCliArgs {
        no_reload,
        no_hooks,
        sub,
        target,
        extra,
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct ConfigCliArgs {
    explain: bool,
    no_reload: bool,
    no_hooks: bool,
    sub: String,
    key: Option<String>,
    val: Option<String>,
    slot: Option<String>,
    cmd: Option<String>,
    desktop_hint: Option<String>,
}

fn parse_config_args(sub_args: &[String]) -> ConfigCliArgs {
    let mut explain = false;
    let mut no_reload = false;
    let mut no_hooks = false;
    let mut slot: Option<String> = None;
    let mut cmd: Option<String> = None;
    let mut desktop_hint: Option<String> = None;
    let mut pos: Vec<&str> = Vec::new();
    let mut idx = 0usize;
    while idx < sub_args.len() {
        let arg = sub_args[idx].as_str();
        if let Some(v) = arg.strip_prefix("--slot=") {
            slot = Some(v.to_string());
            idx += 1;
        } else if let Some(v) = arg.strip_prefix("--cmd=") {
            cmd = Some(v.to_string());
            idx += 1;
        } else if let Some(v) = arg.strip_prefix("--desktop-hint=") {
            desktop_hint = Some(v.to_string());
            idx += 1;
        } else {
            match arg {
                "--explain" => explain = true,
                "--no-reload" => no_reload = true,
                "--no-hooks" => no_hooks = true,
                "--slot" => {
                    if let Some(v) = sub_args.get(idx + 1) {
                        slot = Some(v.clone());
                        idx += 1;
                    }
                }
                "--cmd" => {
                    if let Some(v) = sub_args.get(idx + 1) {
                        cmd = Some(v.clone());
                        idx += 1;
                    }
                }
                "--desktop-hint" => {
                    if let Some(v) = sub_args.get(idx + 1) {
                        desktop_hint = Some(v.clone());
                        idx += 1;
                    }
                }
                other => pos.push(other),
            }
            idx += 1;
        }
    }
    let sub = pos.first().copied().unwrap_or("list").to_string();
    let key = pos.get(1).map(|s| (*s).to_string());
    let val = if pos.len() > 2 {
        Some(pos[2..].join(" "))
    } else {
        None
    };
    ConfigCliArgs {
        explain,
        no_reload,
        no_hooks,
        sub,
        key,
        val,
        slot,
        cmd,
        desktop_hint,
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct PickerCliArgs {
    sub: String,
    query: Option<String>,
    limit: Option<usize>,
}

fn parse_picker_args(sub_args: &[String]) -> Result<PickerCliArgs, String> {
    let mut limit: Option<usize> = None;
    let mut pos: Vec<&str> = Vec::new();
    let mut idx = 0usize;
    while idx < sub_args.len() {
        let a = sub_args[idx].as_str();
        if a == "--limit" || a == "-n" {
            let Some(val_str) = sub_args.get(idx + 1) else {
                return Err(format!("Se esperaba un entero tras '{a}'"));
            };
            let parsed = val_str
                .parse::<usize>()
                .map_err(|_| format!("Límite inválido '{val_str}' tras '{a}'"))?;
            limit = Some(parsed);
            idx += 2;
            continue;
        }
        if let Some(eq_val) = a.strip_prefix("--limit=") {
            let parsed = eq_val
                .parse::<usize>()
                .map_err(|_| format!("Límite inválido '{eq_val}' en '--limit='"))?;
            limit = Some(parsed);
            idx += 1;
            continue;
        }
        pos.push(a);
        idx += 1;
    }

    let sub = pos.first().copied().unwrap_or("clipboard").to_string();
    let query = if pos.len() > 1 {
        let joined = pos[1..].join(" ");
        if joined.trim().is_empty() {
            None
        } else {
            Some(joined)
        }
    } else {
        None
    };

    Ok(PickerCliArgs { sub, query, limit })
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct SoundFxCliArgs {
    sub: String,
    preset: String,
    volume: u8,
    custom: Option<String>,
    critical: bool,
    sync: bool,
}

fn parse_sound_fx_args(sub_args: &[String]) -> Result<SoundFxCliArgs, String> {
    let mut volume: u8 = 75;
    let mut custom: Option<String> = None;
    let mut critical = false;
    let mut sync = false;
    let mut pos: Vec<&str> = Vec::new();

    let mut idx = 0usize;
    while idx < sub_args.len() {
        let arg = sub_args[idx].as_str();
        match arg {
            "--critical" => {
                critical = true;
                idx += 1;
            }
            "--sync" => {
                sync = true;
                idx += 1;
            }
            "--volume" | "-v" => {
                let Some(val_str) = sub_args.get(idx + 1) else {
                    return Err(format!("Se esperaba un entero (0..=100) tras '{arg}'"));
                };
                let parsed = val_str
                    .parse::<i64>()
                    .map_err(|_| format!("Volumen inválido '{val_str}' tras '{arg}'"))?;
                if !(0..=100).contains(&parsed) {
                    return Err(format!(
                        "Volumen fuera de rango '{parsed}' (permitido: 0..=100)"
                    ));
                }
                volume = parsed as u8;
                idx += 2;
            }
            "--custom" => {
                let Some(path_str) = sub_args.get(idx + 1) else {
                    return Err("Se esperaba una ruta tras '--custom'".to_string());
                };
                custom = Some(path_str.clone());
                idx += 2;
            }
            "--help" | "-h" => {
                pos.push("help");
                idx += 1;
            }
            other => {
                if let Some(eq_vol) = other.strip_prefix("--volume=") {
                    let parsed = eq_vol
                        .parse::<i64>()
                        .map_err(|_| format!("Volumen inválido '{eq_vol}' en '--volume='"))?;
                    if !(0..=100).contains(&parsed) {
                        return Err(format!(
                            "Volumen fuera de rango '{parsed}' (permitido: 0..=100)"
                        ));
                    }
                    volume = parsed as u8;
                } else if let Some(eq_custom) = other.strip_prefix("--custom=") {
                    custom = Some(eq_custom.to_string());
                } else {
                    pos.push(other);
                }
                idx += 1;
            }
        }
    }

    let sub = pos.first().copied().unwrap_or("list").to_string();
    let preset = pos
        .get(1)
        .copied()
        .filter(|s| !s.trim().is_empty())
        .unwrap_or("crystal")
        .to_string();

    Ok(SoundFxCliArgs {
        sub,
        preset,
        volume,
        custom,
        critical,
        sync,
    })
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct BiometricCliArgs {
    sub: String,
    kind: Option<String>,
    dry_run: bool,
    no_reload: bool,
    keep_pkg: bool,
}

fn parse_biometric_args(sub_args: &[String]) -> BiometricCliArgs {
    let mut dry_run = false;
    let mut no_reload = false;
    let mut keep_pkg = false;
    let mut pos: Vec<&str> = Vec::new();
    for arg in sub_args {
        match arg.as_str() {
            "--dry-run" => dry_run = true,
            "--no-reload" => no_reload = true,
            "--keep-pkg" => keep_pkg = true,
            other => pos.push(other),
        }
    }
    let sub = pos.first().copied().unwrap_or("status").to_string();
    let kind = pos.get(1).map(|s| (*s).to_string());
    BiometricCliArgs {
        sub,
        kind,
        dry_run,
        no_reload,
        keep_pkg,
    }
}

fn invoked_bin_name() -> String {
    "nimbo".to_string()
}

fn main() {
    let bin_name = invoked_bin_name();
    let raw_args: Vec<String> = env::args().skip(1).collect();
    let (json_flag, args) = split_global_json_flag(raw_args);
    let cmd = args.first().map(String::as_str).unwrap_or("doctor");

    let root = repo_root();
    let manifest_path = root.join("manifests/packages.toml");

    match cmd {
        "doctor" | "status" => {
            let fix_flag = args.iter().skip(1).any(|a| a == "--fix");
            run_doctor(&manifest_path, json_flag, fix_flag);
        }
        "pkgs" => {
            let parsed = parse_pkgs_args(&args[1..]);
            if parsed.check {
                run_pkgs_check(&manifest_path, parsed.module.as_deref(), json_flag);
            } else {
                run_pkgs(
                    &manifest_path,
                    parsed.module.as_deref(),
                    parsed.raw,
                    json_flag,
                );
            }
        }
        "link" => {
            let (dry_run, modules) = parse_link_args(&args[1..]);
            run_link(&root, &manifest_path, &modules, dry_run, json_flag);
        }
        "unlink" => {
            let (dry_run, modules) = parse_link_args(&args[1..]);
            run_unlink(&root, &manifest_path, &modules, dry_run, json_flag);
        }
        "wallpaper" | "wall" => {
            let parsed = parse_wallpaper_args(&args[1..]);
            run_wallpaper(&root, &parsed, json_flag);
        }
        "theme" | "nimbo" => {
            let parsed = parse_theme_args(&args[1..]);
            run_theme(&root, &parsed, json_flag);
        }
        "config" | "cfg" => {
            if args.get(1).map(String::as_str) == Some("refresh") {
                match lifecycle::parse_refresh_config_args(&args[2..]) {
                    Ok(parsed) => lifecycle::run_refresh_config_cli(&root, &parsed, json_flag),
                    Err(err) => {
                        if json_flag {
                            println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                        } else {
                            eprintln!("{err}");
                        }
                        std::process::exit(1);
                    }
                }
            } else {
                let parsed = parse_config_args(&args[1..]);
                run_config(&root, &parsed, json_flag);
            }
        }
        "refresh-config" | "refresh" => match lifecycle::parse_refresh_config_args(&args[1..]) {
            Ok(parsed) => lifecycle::run_refresh_config_cli(&root, &parsed, json_flag),
            Err(err) => {
                if json_flag {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                } else {
                    eprintln!("{err}");
                }
                std::process::exit(1);
            }
        },
        "update" | "upgrade" => match lifecycle::parse_update_args(&args[1..]) {
            Ok(parsed) => lifecycle::run_update_cli(&root, &parsed, json_flag),
            Err(err) => {
                if json_flag {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                } else {
                    eprintln!("{err}");
                }
                std::process::exit(1);
            }
        },
        "snapshot" | "snap" | "snapshots" => match snapshot::parse_snapshot_args(&args[1..]) {
            Ok(parsed) => snapshot::run_snapshot_cli(&root, &parsed, json_flag),
            Err(err) => {
                if json_flag {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                } else {
                    eprintln!("{err}");
                }
                std::process::exit(1);
            }
        },
        "gpu" => {
            let sub = args.get(1).map(String::as_str).unwrap_or("status");
            run_gpu(sub, json_flag);
        }
        "picker" => match parse_picker_args(&args[1..]) {
            Ok(parsed) => run_picker(&root, &parsed, json_flag),
            Err(e) => {
                eprintln!("{e}");
                std::process::exit(1);
            }
        },
        "sound-fx" | "sfx" => match parse_sound_fx_args(&args[1..]) {
            Ok(parsed) => run_sound_fx(&root, &parsed, json_flag),
            Err(e) => {
                eprintln!("{e}");
                std::process::exit(1);
            }
        },
        "biometric" | "bio" => {
            let parsed = parse_biometric_args(&args[1..]);
            run_biometric(&root, &parsed, json_flag);
        }
        "caps" => {
            let refresh = args.iter().skip(1).any(|a| a == "--refresh");
            run_caps(refresh, json_flag);
        }
        "spectrum" | "audio-spectrum" => {
            match spectrum::parse_spectrum_args(&args[1..]) {
                Ok(parsed) => spectrum::run_spectrum(&parsed),
                Err(err) => {
                    eprintln!("Error en argumentos de spectrum: {err}");
                    std::process::exit(1);
                }
            }
        }
        "plugins" | "plugin" => match plugins::parse_plugins_args(&args[1..]) {
            Ok(parsed) => plugins::run_plugins_cli(&root, &parsed, json_flag),
            Err(err) => {
                if json_flag {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                } else {
                    eprintln!("{err}");
                }
                std::process::exit(1);
            }
        },
        "monitor" | "sysmon" => match monitor::parse_monitor_args(&args[1..]) {
            Ok(parsed) => monitor::run_monitor(&parsed, json_flag),
            Err(err) => {
                if json_flag {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                } else {
                    eprintln!("{err}");
                }
                std::process::exit(1);
            }
        },
        "greeter" | "sddm" => match greeter::parse_greeter_args(&args[1..]) {
            Ok(parsed) => greeter::run_greeter_cli(&root, &parsed, json_flag),
            Err(err) => {
                if json_flag {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                } else {
                    eprintln!("{err}");
                }
                std::process::exit(1);
            }
        },
        "install" | "installer" | "setup" => match installer::parse_install_args(&args[1..]) {
            Ok(parsed) => installer::run_install_cli(&root, &parsed, json_flag),
            Err(err) => {
                if json_flag {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                } else {
                    eprintln!("{err}");
                }
                std::process::exit(1);
            }
        },
        "hooks" | "hook" => match hooks::parse_hooks_args(&args[1..]) {
            Ok(parsed) => hooks::run_hooks_cli(&root, &parsed, json_flag),
            Err(err) => {
                if json_flag {
                    println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                } else {
                    eprintln!("{err}");
                }
                std::process::exit(1);
            }
        },
        "completions" | "completion" => {
            if args
                .get(1)
                .is_some_and(|a| matches!(a.as_str(), "help" | "--help" | "-h"))
            {
                println!("Uso: {bin_name} completions <zsh|bash|fish> [--json]");
                return;
            }
            match completions::parse_completions_args(&args[1..]) {
                Ok(shell) => completions::run_completions_cli(shell, json_flag),
                Err(err) => {
                    if json_flag {
                        println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
                    } else {
                        eprintln!("{err}");
                    }
                    std::process::exit(1);
                }
            }
        }
        "help" | "--help" | "-h" => print_help(&bin_name),
        other => {
            eprintln!("Comando desconocido: '{other}'. Usa '{bin_name} help'.");
            std::process::exit(1);
        }
    }
}

const RAM_BUDGET_MAX_MIB: f64 = 500.0;

#[derive(Debug, Clone)]
struct DoctorPaths {
    config_nimbo_dir: PathBuf,
    plugins_dir: PathBuf,
    state_nimbo_dir: PathBuf,
    shim_hyprctl: PathBuf,
    nimbo_conf: PathBuf,
    defaults_conf: PathBuf,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
struct DoctorAuditReport {
    issues_found: Vec<String>,
    repairs_applied: Vec<String>,
}

fn compute_shell_ram_metrics(procs: &[thermal::ProcessFootprint]) -> (f64, f64, bool) {
    let mut quickshell_rss_mib = 0.0;
    let mut total_shell_rss_mib = 0.0;
    for p in procs {
        total_shell_rss_mib += p.rss_mib;
        if p.name.eq_ignore_ascii_case("quickshell") || p.name.eq_ignore_ascii_case("qs") {
            quickshell_rss_mib += p.rss_mib;
        }
    }
    let ram_budget_ok = quickshell_rss_mib < RAM_BUDGET_MAX_MIB;
    (quickshell_rss_mib, total_shell_rss_mib, ram_budget_ok)
}

fn resolve_doctor_paths(manifest_path: &Path) -> DoctorPaths {
    let config_home = if let Ok(xdg) = env::var("XDG_CONFIG_HOME")
        && !xdg.trim().is_empty()
    {
        PathBuf::from(xdg)
    } else {
        linker::expand_home("~/.config")
    };
    let state_home = if let Ok(xdg) = env::var("XDG_STATE_HOME")
        && !xdg.trim().is_empty()
    {
        PathBuf::from(xdg)
    } else {
        linker::expand_home("~/.local/state")
    };

    let config_nimbo_dir = config_home.join("nimbo");
    let plugins_dir = plugins::default_plugins_dir();
    let state_nimbo_dir = state_home.join("nimbo");
    let shim_hyprctl = linker::expand_home("~/.local/bin/waywallen-hyprctl-shim/hyprctl");
    let nimbo_conf = config_nimbo_dir.join("nimbo.conf");
    let defaults_conf = manifest_path
        .parent()
        .and_then(|p| p.parent())
        .map(|root| root.join("dots/nimbo/defaults.conf"))
        .filter(|p| p.exists())
        .unwrap_or_else(|| repo_root().join("dots/nimbo/defaults.conf"));

    DoctorPaths {
        config_nimbo_dir,
        plugins_dir,
        state_nimbo_dir,
        shim_hyprctl,
        nimbo_conf,
        defaults_conf,
    }
}

fn collect_orphan_tmp_files(dir: &Path, now: SystemTime) -> Vec<PathBuf> {
    let Ok(entries) = fs::read_dir(dir) else {
        return Vec::new();
    };
    let mut found = Vec::new();
    for entry in entries.flatten() {
        let fname = entry.file_name();
        let Some(name) = fname.to_str() else {
            continue;
        };
        if !name.contains(".tmp.") {
            continue;
        }
        let path = entry.path();
        let Ok(meta) = fs::symlink_metadata(&path) else {
            continue;
        };
        if !meta.file_type().is_file() {
            continue;
        }
        let Ok(mtime) = meta.modified() else {
            continue;
        };
        let Ok(age) = now.duration_since(mtime) else {
            continue;
        };
        if age.as_secs() > 60 {
            found.push(path);
        }
    }
    found.sort();
    found
}

fn audit_and_repair_doctor(
    paths: &DoctorPaths,
    links: &[manifest::LinkSpec],
    fix: bool,
    now: SystemTime,
) -> DoctorAuditReport {
    let mut report = DoctorAuditReport::default();

    for (label, dir) in [
        ("~/.config/nimbo", &paths.config_nimbo_dir),
        ("~/.config/nimbo/plugins", &paths.plugins_dir),
        ("~/.local/state/nimbo", &paths.state_nimbo_dir),
    ] {
        if !dir.is_dir() {
            report
                .issues_found
                .push(format!("Falta directorio {label} ({})", dir.display()));
            if fix && fs::create_dir_all(dir).is_ok() {
                report
                    .repairs_applied
                    .push(format!("Directorio creado: {}", dir.display()));
            }
        }
    }

    for dir in [&paths.config_nimbo_dir, &paths.state_nimbo_dir] {
        for tmp_path in collect_orphan_tmp_files(dir, now) {
            report.issues_found.push(format!(
                "Archivo temporal huérfano (>60s): {}",
                tmp_path.display()
            ));
            if fix && fs::remove_file(&tmp_path).is_ok() {
                report.repairs_applied.push(format!(
                    "Temporal huérfano eliminado: {}",
                    tmp_path.display()
                ));
            }
        }
    }

    for spec in links {
        let target = linker::expand_home(&spec.target);
        if let Ok(meta) = fs::symlink_metadata(&target)
            && meta.file_type().is_symlink()
            && !target.exists()
        {
            let dest = fs::read_link(&target)
                .map(|p| p.display().to_string())
                .unwrap_or_else(|_| "desconocido".to_string());
            report.issues_found.push(format!(
                "Symlink colgante en '{}' ({} -> {})",
                spec.module,
                target.display(),
                dest
            ));
        }
    }

    if fs::symlink_metadata(&paths.shim_hyprctl).is_ok() {
        report.issues_found.push(format!(
            "Shim obsoleto waywallen-hyprctl-shim detectado (reemplazado por any_window=\"none\" + D-Bus): {}",
            paths.shim_hyprctl.display()
        ));
        if fix && fs::remove_file(&paths.shim_hyprctl).is_ok() {
            if let Some(parent) = paths.shim_hyprctl.parent() {
                let _ = fs::remove_dir(parent);
            }
            report.repairs_applied.push(format!(
                "Eliminado shim obsoleto {}",
                paths.shim_hyprctl.display()
            ));
        }
    }

    if fix && fs::symlink_metadata(&paths.nimbo_conf).is_err() && paths.defaults_conf.is_file() {
        if let Some(parent) = paths.nimbo_conf.parent() {
            let _ = fs::create_dir_all(parent);
        }
        if fs::copy(&paths.defaults_conf, &paths.nimbo_conf).is_ok() {
            report.repairs_applied.push(format!(
                "Copiado {} -> {}",
                paths.defaults_conf.display(),
                paths.nimbo_conf.display()
            ));
        }
    }

    report
}

fn run_doctor(manifest_path: &Path, json: bool, fix: bool) {
    let sys = detect_system();
    let therm = read_thermal_snapshot();
    let manifest = load_manifest(manifest_path).unwrap_or_default();
    let cpu_idle_ok = therm.cpu_usage_pct <= manifest.system.target_idle_cpu_percent_max;
    let (quickshell_rss_mib, total_shell_rss_mib, ram_budget_ok) =
        compute_shell_ram_metrics(&therm.shell_processes);
    let btrfs_root = detect_btrfs_root();
    let snapshot_tool = detect_snapshot_tool();
    let paths = resolve_doctor_paths(manifest_path);
    let audit = audit_and_repair_doctor(&paths, &manifest.links, fix, SystemTime::now());

    if json {
        let fans_json = therm
            .fans_rpm
            .iter()
            .map(|(n, rpm)| format!("{{\"sensor\":\"{}\",\"rpm\":{rpm}}}", json_escape(n)))
            .collect::<Vec<_>>()
            .join(",");
        let procs_json = therm
            .shell_processes
            .iter()
            .map(|p| {
                format!(
                    "{{\"pid\":{},\"name\":\"{}\",\"rss_mib\":{:.1}}}",
                    p.pid,
                    json_escape(&p.name),
                    p.rss_mib
                )
            })
            .collect::<Vec<_>>()
            .join(",");

        println!(
            "{{\"distro\":\"{}\",\"family\":\"{}\",\"kernel\":\"{}\",\"cpu_model\":\"{}\",\"cpu_threads\":{},\"user_host\":\"{}\",\"cpu_usage_pct\":{:.1},\"cpu_idle_budget_ok\":{},\"target_idle_cpu_percent_max\":{:.1},\"gpu_usage_pct\":{},\"igpu_model\":\"{}\",\"dgpu_present\":{},\"dgpu_name\":\"{}\",\"dgpu_power_state\":\"{}\",\"dgpu_usage_pct\":{},\"dgpu_temp_c\":{},\"dgpu_vram_used_mib\":{},\"dgpu_vram_total_mib\":{},\"dgpu_power_watts\":{},\"mem_total_mib\":{},\"mem_used_mib\":{},\"mem_avail_mib\":{},\"cpu_temp_c\":{},\"gpu_temp_c\":{},\"nvme_temp_c\":{},\"ram_temp_c\":{},\"board_temp_c\":{},\"package_power_watts\":{},\"battery_pct\":{},\"battery_status\":\"{}\",\"brightness_pct\":{},\"net_rx_kibs\":{:.1},\"net_tx_kibs\":{:.1},\"target_idle_watts_max\":{:.1},\"fans\":[{}],\"desktop_processes\":[{}],\"quickshell_rss_mib\":{:.1},\"total_shell_rss_mib\":{:.1},\"ram_budget_max_mib\":{:.1},\"ram_budget_ok\":{},\"btrfs_root\":{},\"snapshot_tool\":\"{}\",\"issues_found\":{},\"repairs_applied\":{}}}",
            json_escape(&sys.pretty_name),
            json_escape(sys.family.as_str()),
            json_escape(&sys.kernel),
            json_escape(&sys.cpu_model),
            sys.cpu_threads,
            json_escape(&sys.user_host),
            therm.cpu_usage_pct,
            cpu_idle_ok,
            manifest.system.target_idle_cpu_percent_max,
            therm.gpu_usage_pct,
            json_escape(&therm.igpu_model),
            therm.has_dgpu,
            json_escape(&therm.dgpu_name),
            json_escape(&therm.dgpu_power_state),
            therm.dgpu_usage_pct,
            therm
                .dgpu_temp_c
                .map(|v| format!("{v:.1}"))
                .unwrap_or_else(|| "null".to_string()),
            therm.dgpu_vram_used_mib,
            therm
                .dgpu_vram_total_mib
                .map(|v| v.to_string())
                .unwrap_or_else(|| "null".to_string()),
            therm
                .dgpu_power_watts
                .map(|v| format!("{v:.2}"))
                .unwrap_or_else(|| "null".to_string()),
            sys.mem_total_mib,
            sys.mem_used_mib,
            sys.mem_avail_mib,
            therm
                .cpu_temp_c
                .map(|v| format!("{v:.1}"))
                .unwrap_or_else(|| "null".to_string()),
            therm
                .gpu_temp_c
                .map(|v| format!("{v:.1}"))
                .unwrap_or_else(|| "null".to_string()),
            therm
                .nvme_temp_c
                .map(|v| format!("{v:.1}"))
                .unwrap_or_else(|| "null".to_string()),
            therm
                .ram_temp_c
                .map(|v| format!("{v:.1}"))
                .unwrap_or_else(|| "null".to_string()),
            therm
                .board_temp_c
                .map(|v| format!("{v:.1}"))
                .unwrap_or_else(|| "null".to_string()),
            therm
                .package_power_watts
                .map(|v| format!("{v:.2}"))
                .unwrap_or_else(|| "null".to_string()),
            therm
                .battery_pct
                .map(|v| v.to_string())
                .unwrap_or_else(|| "null".to_string()),
            json_escape(&therm.battery_status),
            therm
                .brightness_pct
                .map(|v| v.to_string())
                .unwrap_or_else(|| "null".to_string()),
            therm.net_rx_kibs,
            therm.net_tx_kibs,
            manifest.system.target_idle_watts_max,
            fans_json,
            procs_json,
            quickshell_rss_mib,
            total_shell_rss_mib,
            RAM_BUDGET_MAX_MIB,
            ram_budget_ok,
            btrfs_root,
            json_escape(snapshot_tool),
            format_json_str_array(&audit.issues_found),
            format_json_str_array(&audit.repairs_applied)
        );
        return;
    }

    println!("=== NIMBO SYSTEM & THERMAL DOCTOR ===");
    println!(
        "OS / Distro   : {} [id: {}, familia: {}, kernel: {}]",
        sys.pretty_name,
        sys.distro_id,
        sys.family.as_str(),
        sys.kernel
    );
    println!(
        "Memoria RAM   : {} MiB usados / {} MiB totales ({} MiB disponibles)",
        sys.mem_used_mib, sys.mem_total_mib, sys.mem_avail_mib
    );
    println!(
        "Helper AUR    : {}",
        sys.aur_helper.as_deref().unwrap_or("no detectado")
    );

    println!("\n--- Telemetría Térmica y Energética (lectura directa /sys/class/hwmon, 0 forks) ---");
    let cpu_alert = if cpu_idle_ok {
        format!(
            " [OK: <= {:.1}% objetivo de reposo]",
            manifest.system.target_idle_cpu_percent_max
        )
    } else {
        format!(
            " [ALERTA: > {:.1}% objetivo de reposo]",
            manifest.system.target_idle_cpu_percent_max
        )
    };
    println!("Uso de CPU    : {:.1}%{}", therm.cpu_usage_pct, cpu_alert);

    if let Some(w) = therm.package_power_watts {
        let alert = if w > manifest.system.target_idle_watts_max {
            format!(
                " [ALERTA: > {:.1}W objetivo de reposo; hay procesos impidiendo C-states]",
                manifest.system.target_idle_watts_max
            )
        } else {
            " [OK: dentro de presupuesto térmico]".to_string()
        };
        println!("Potencia APU  : {w:.2} W{alert}");
    }
    if let Some(t) = therm.cpu_temp_c {
        println!("Temp Sensor 1 : {t:.1} °C");
    }
    if let Some(t) = therm.gpu_temp_c {
        println!(
            "GPU Integrada : {}% uso | {t:.1} °C ({})",
            therm.gpu_usage_pct, therm.igpu_model
        );
    } else {
        println!(
            "GPU Integrada : {}% uso ({})",
            therm.gpu_usage_pct, therm.igpu_model
        );
    }

    if !therm.has_dgpu {
        println!("GPU Dedicada  : {}", thermal::SINGLE_GPU_DGPU_LABEL);
    } else {
        let dgpu_vram_display = match therm.dgpu_vram_total_mib {
            Some(total) => format!("{} / {} MiB VRAM", therm.dgpu_vram_used_mib, total),
            None if therm.dgpu_power_state.contains("D3cold") => "N/A (D3cold)".to_string(),
            None => "—".to_string(),
        };
        println!(
            "GPU Dedicada  : {}% uso | {} °C | {} | {:.2} W ({} - {})",
            therm.dgpu_usage_pct,
            therm
                .dgpu_temp_c
                .map(|v| format!("{v:.1}"))
                .unwrap_or_else(|| "—".to_string()),
            dgpu_vram_display,
            therm.dgpu_power_watts.unwrap_or(0.0),
            therm.dgpu_name,
            therm.dgpu_power_state
        );
    }

    for (fan_name, rpm) in &therm.fans_rpm {
        println!("Ventilador    : {fan_name} -> {rpm} RPM");
    }

    println!("\n--- Huella del Desktop Shell Activo ---");
    for p in &therm.shell_processes {
        println!(
            "PID {:<7} | {:<14} | {:>7.1} MiB RAM | {}",
            p.pid, p.name, p.rss_mib, p.cmdline
        );
    }
    let ram_status = if ram_budget_ok { "OK" } else { "ALERTA" };
    println!(
        "Quickshell RSS: {:.1} / {:.1} MiB [{}]",
        quickshell_rss_mib, RAM_BUDGET_MAX_MIB, ram_status
    );
    println!("Total Shell   : {total_shell_rss_mib:.1} MiB RAM");

    println!("\n--- Almacenamiento, Snapshots y Salud Nimbo ---");
    println!(
        "Raíz Btrfs    : {}",
        if btrfs_root { "sí" } else { "no" }
    );
    println!("Snapshots     : {snapshot_tool}");
    if audit.issues_found.is_empty() {
        println!("Incidencias   : ninguna");
    } else {
        println!("Incidencias   : {}", audit.issues_found.len());
        for issue in &audit.issues_found {
            println!("  [!] {issue}");
        }
    }
    if fix {
        if audit.repairs_applied.is_empty() {
            println!("Reparaciones  : ninguna requerida");
        } else {
            println!("Reparaciones  : {}", audit.repairs_applied.len());
            for rep in &audit.repairs_applied {
                println!("  [+] {rep}");
            }
        }
    }

    println!("\n--- Binarios Base Detectados ---");
    for bin in [
        "Hyprland",
        "hyprctl",
        "quickshell",
        "matugen",
        "awww",
        "kitty",
        "zsh",
        "starship",
        "nvim",
        "yazi",
    ] {
        let exists = which_exists(bin) || (bin == "awww" && which_exists("swww"));
        let status = if exists { "OK" } else { "FALTA" };
        println!("  {:<14}: {}", bin, status);
    }
}

fn format_json_str_array(items: &[String]) -> String {
    let joined = items
        .iter()
        .map(|s| format!("\"{}\"", json_escape(s)))
        .collect::<Vec<_>>()
        .join(",");
    format!("[{joined}]")
}

fn validate_module_filter(manifest: &manifest::Manifest, filter_mod: Option<&str>) {
    if let Some(m) = filter_mod
        && !manifest.modules.contains_key(m)
    {
        let available: Vec<&str> = manifest.modules.keys().map(String::as_str).collect();
        eprintln!(
            "Módulo desconocido: '{m}'. Módulos disponibles: {}",
            available.join(", ")
        );
        std::process::exit(1);
    }
}

fn run_pkgs(manifest_path: &Path, filter_mod: Option<&str>, raw: bool, json: bool) {
    let sys = detect_system();
    let manifest = match load_manifest(manifest_path) {
        Ok(m) => m,
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(1);
        }
    };
    validate_module_filter(&manifest, filter_mod);

    let mut native_dedup = Vec::new();
    let mut seen_native = BTreeSet::new();
    let mut aur_dedup = Vec::new();
    let mut seen_aur = BTreeSet::new();
    let mut copr_dedup = Vec::new();
    let mut seen_copr = BTreeSet::new();
    let mut mod_entries_json = Vec::new();

    for (name, spec) in &manifest.modules {
        if let Some(f) = filter_mod
            && f != name
        {
            continue;
        }
        let include_in_mandatory = filter_mod.is_some() || !spec.optional;
        let native_slice = native_pkgs_for_family(spec, &sys.family);
        if include_in_mandatory {
            for pkg in native_slice {
                if seen_native.insert(pkg.clone()) {
                    native_dedup.push(pkg.clone());
                }
            }
            if matches!(sys.family, DistroFamily::Arch | DistroFamily::Unknown(_)) {
                for pkg in &spec.aur {
                    if seen_aur.insert(pkg.clone()) {
                        aur_dedup.push(pkg.clone());
                    }
                }
            }
            if matches!(sys.family, DistroFamily::Fedora) {
                for repo in &spec.copr {
                    if seen_copr.insert(repo.clone()) {
                        copr_dedup.push(repo.clone());
                    }
                }
            }
        }

        if json {
            mod_entries_json.push(format!(
                "\"{}\":{{\"optional\":{},\"description\":\"{}\",\"native\":{},\"aur\":{},\"copr\":{}}}",
                json_escape(name),
                spec.optional,
                json_escape(&spec.description),
                format_json_str_array(native_slice),
                format_json_str_array(&spec.aur),
                format_json_str_array(&spec.copr),
            ));
        }
    }

    if raw {
        use std::io::Write;
        let mut out = std::io::stdout().lock();
        for pkg in native_dedup.iter().chain(aur_dedup.iter()) {
            if writeln!(out, "{pkg}").is_err() {
                break;
            }
        }
        return;
    }

    if json {
        println!(
            "{{\"distro\":\"{}\",\"family\":\"{}\",\"native_packages\":{},\"aur_packages\":{},\"copr_repos\":{},\"modules\":{{{}}}}}",
            json_escape(&sys.pretty_name),
            json_escape(sys.family.as_str()),
            format_json_str_array(&native_dedup),
            format_json_str_array(&aur_dedup),
            format_json_str_array(&copr_dedup),
            mod_entries_json.join(",")
        );
        return;
    }

    println!(
        "=== NIMBO PACKAGE PLAN ({}) ===",
        sys.family.as_str().to_uppercase()
    );
    for (name, spec) in &manifest.modules {
        if let Some(f) = filter_mod
            && f != name
        {
            continue;
        }
        let opt_tag = if spec.optional { " (opcional)" } else { "" };
        println!("\n[{}]{} — {}", name, opt_tag, spec.description);
        match sys.family {
            DistroFamily::Arch => {
                println!("  pacman : {}", spec.arch.join(" "));
                if !spec.aur.is_empty() {
                    println!("  aur    : {}", spec.aur.join(" "));
                }
            }
            DistroFamily::Fedora => {
                if !spec.copr.is_empty() {
                    println!("  copr   : {}", spec.copr.join(", "));
                }
                println!("  dnf    : {}", spec.fedora.join(" "));
            }
            DistroFamily::NixOS => {
                println!("  nix    : {}", spec.nix.join(" "));
            }
            DistroFamily::Unknown(_) => {
                println!("  arch   : {}", spec.arch.join(" "));
            }
        }
    }
}

fn run_pkgs_check(manifest_path: &Path, filter_mod: Option<&str>, json: bool) {
    let sys = detect_system();
    let manifest = match load_manifest(manifest_path) {
        Ok(m) => m,
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(1);
        }
    };
    validate_module_filter(&manifest, filter_mod);

    let mut module_pkg_lists: Vec<(String, bool, Vec<String>)> = Vec::new();
    let mut all_unique = Vec::new();
    let mut seen = BTreeSet::new();
    let mut detect_candidates = Vec::new();
    let mut seen_detect = BTreeSet::new();

    for (name, spec) in &manifest.modules {
        if let Some(f) = filter_mod
            && f != name
        {
            continue;
        }
        let include_in_mandatory = filter_mod.is_some() || !spec.optional;
        let mut mod_pkgs = Vec::new();
        let native_slice = native_pkgs_for_family(spec, &sys.family);
        for p in native_slice {
            mod_pkgs.push(p.clone());
            if seen_detect.insert(p.clone()) {
                detect_candidates.push(p.clone());
            }
            if include_in_mandatory && seen.insert(p.clone()) {
                all_unique.push(p.clone());
            }
        }
        if matches!(sys.family, DistroFamily::Arch | DistroFamily::Unknown(_)) {
            for p in &spec.aur {
                mod_pkgs.push(p.clone());
                if seen_detect.insert(p.clone()) {
                    detect_candidates.push(p.clone());
                }
                if include_in_mandatory && seen.insert(p.clone()) {
                    all_unique.push(p.clone());
                }
            }
        }
        module_pkg_lists.push((name.clone(), spec.optional, mod_pkgs));
    }

    let (checker, installed_set) = detect_installed_packages(&sys.family, &detect_candidates);

    let mut installed_all = Vec::new();
    let mut missing_all = Vec::new();
    for p in &all_unique {
        if installed_set.contains(p) {
            installed_all.push(p.clone());
        } else {
            missing_all.push(p.clone());
        }
    }

    if json {
        let mut mod_json_parts = Vec::new();
        for (mname, is_optional, mpkgs) in &module_pkg_lists {
            let m_inst: Vec<String> = mpkgs
                .iter()
                .filter(|p| installed_set.contains(*p))
                .cloned()
                .collect();
            let m_miss: Vec<String> = mpkgs
                .iter()
                .filter(|p| !installed_set.contains(*p))
                .cloned()
                .collect();
            mod_json_parts.push(format!(
                "\"{}\":{{\"optional\":{},\"installed\":{},\"missing\":{}}}",
                json_escape(mname),
                is_optional,
                format_json_str_array(&m_inst),
                format_json_str_array(&m_miss)
            ));
        }
        println!(
            "{{\"distro\":\"{}\",\"family\":\"{}\",\"checker\":\"{}\",\"total\":{},\"installed_count\":{},\"missing_count\":{},\"all_installed\":{},\"installed\":{},\"missing\":{},\"modules\":{{{}}}}}",
            json_escape(&sys.pretty_name),
            json_escape(sys.family.as_str()),
            json_escape(checker),
            all_unique.len(),
            installed_all.len(),
            missing_all.len(),
            missing_all.is_empty(),
            format_json_str_array(&installed_all),
            format_json_str_array(&missing_all),
            mod_json_parts.join(",")
        );
        return;
    }

    println!(
        "=== NIMBO PACKAGE CHECK ({} via {}) ===",
        sys.family.as_str().to_uppercase(),
        checker
    );
    for (mname, is_optional, mpkgs) in &module_pkg_lists {
        let m_miss: Vec<&str> = mpkgs
            .iter()
            .filter(|p| !installed_set.contains(*p))
            .map(String::as_str)
            .collect();
        let ok_count = mpkgs.len().saturating_sub(m_miss.len());
        let opt_tag = if *is_optional { " (opcional)" } else { "" };
        if m_miss.is_empty() {
            println!(
                "  [{:<12}]{} OK ({}/{} instalados)",
                mname,
                opt_tag,
                ok_count,
                mpkgs.len()
            );
        } else if *is_optional {
            println!(
                "  [{:<12}]{} NO INSTALADOS ({}/{} instalados): {}",
                mname,
                opt_tag,
                ok_count,
                mpkgs.len(),
                m_miss.join(", ")
            );
        } else {
            println!(
                "  [{:<12}] FALTAN {} ({}/{} instalados): {}",
                mname,
                m_miss.len(),
                ok_count,
                mpkgs.len(),
                m_miss.join(", ")
            );
        }
    }
    println!(
        "\nResumen: {}/{} paquetes obligatorios instalados ({} faltantes).",
        installed_all.len(),
        all_unique.len(),
        missing_all.len()
    );
}

fn parse_link_args(args: &[String]) -> (bool, Vec<String>) {
    let mut dry_run = false;
    let mut modules = Vec::new();
    let mut i = 0;
    while i < args.len() {
        let a = args[i].as_str();
        if a == "--dry-run" {
            dry_run = true;
        } else if a == "--module" || a == "-m" {
            if let Some(m) = args.get(i + 1) {
                modules.push(m.clone());
                i += 1;
            } else {
                eprintln!("Falta el nombre tras {a}");
                std::process::exit(1);
            }
        } else if let Some(m) = a.strip_prefix("--module=") {
            if !m.is_empty() {
                modules.push(m.to_string());
            }
        } else if a.starts_with('-') {
            eprintln!("Opción desconocida para link/unlink: '{a}'");
            std::process::exit(1);
        } else if !a.is_empty() {
            modules.push(a.to_string());
        }
        i += 1;
    }
    (dry_run, modules)
}

fn filter_manifest_links(
    all_links: &[manifest::LinkSpec],
    modules: &[String],
) -> Vec<manifest::LinkSpec> {
    if modules.is_empty() {
        return all_links.to_vec();
    }
    for m in modules {
        if !all_links.iter().any(|l| &l.module == m) {
            eprintln!("Módulo no encontrado en manifest: '{m}'.");
            std::process::exit(1);
        }
    }
    all_links
        .iter()
        .filter(|l| modules.iter().any(|m| m == &l.module))
        .cloned()
        .collect()
}

fn run_link(
    root: &Path,
    manifest_path: &Path,
    modules: &[String],
    dry_run: bool,
    json: bool,
) {
    let manifest = match load_manifest(manifest_path) {
        Ok(m) => m,
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(1);
        }
    };
    let selected = filter_manifest_links(&manifest.links, modules);

    match linker::apply_links(root, &selected, dry_run) {
        Ok(outcomes) => {
            if json {
                let items = outcomes
                    .iter()
                    .map(|o| {
                        let bak_json = o
                            .backup
                            .as_ref()
                            .map(|b| format!("\"{}\"", json_escape(&b.to_string_lossy())))
                            .unwrap_or_else(|| "null".to_string());
                        format!(
                            "{{\"module\":\"{}\",\"source\":\"{}\",\"target\":\"{}\",\"backup\":{},\"status\":\"{}\",\"dry_run\":{}}}",
                            json_escape(&o.module),
                            json_escape(&o.source.to_string_lossy()),
                            json_escape(&o.target.to_string_lossy()),
                            bak_json,
                            json_escape(&o.status),
                            dry_run
                        )
                    })
                    .collect::<Vec<_>>()
                    .join(",");
                println!("[{items}]");
                return;
            }
            for o in outcomes {
                let bak_info = o
                    .backup
                    .as_ref()
                    .map(|b| format!(" [backup: {}]", b.display()))
                    .unwrap_or_default();
                println!(
                    "[{}] {} -> {} ({}){}",
                    o.module,
                    o.target.display(),
                    o.source.display(),
                    o.status,
                    bak_info
                );
            }
        }
        Err(e) => {
            eprintln!("Error aplicando symlinks: {e}");
            std::process::exit(1);
        }
    }
}

fn run_unlink(
    root: &Path,
    manifest_path: &Path,
    modules: &[String],
    dry_run: bool,
    json: bool,
) {
    let manifest = match load_manifest(manifest_path) {
        Ok(m) => m,
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(1);
        }
    };
    let selected = filter_manifest_links(&manifest.links, modules);

    match linker::unlink_links(root, &selected, dry_run) {
        Ok(outcomes) => {
            if json {
                let items = outcomes
                    .iter()
                    .map(|o| {
                        let dest_json = o
                            .link_dest
                            .as_ref()
                            .map(|p| format!("\"{}\"", json_escape(&p.to_string_lossy())))
                            .unwrap_or_else(|| "null".to_string());
                        let bak_json = o
                            .restored_backup
                            .as_ref()
                            .map(|b| format!("\"{}\"", json_escape(&b.to_string_lossy())))
                            .unwrap_or_else(|| "null".to_string());
                        format!(
                            "{{\"module\":\"{}\",\"target\":\"{}\",\"link_dest\":{},\"restored_backup\":{},\"unlinked\":{},\"status\":\"{}\",\"dry_run\":{}}}",
                            json_escape(&o.module),
                            json_escape(&o.target.to_string_lossy()),
                            dest_json,
                            bak_json,
                            o.unlinked,
                            json_escape(&o.status),
                            dry_run
                        )
                    })
                    .collect::<Vec<_>>()
                    .join(",");
                println!("[{items}]");
                return;
            }
            for o in outcomes {
                let bak_info = o
                    .restored_backup
                    .as_ref()
                    .map(|b| format!(" [backup: {}]", b.display()))
                    .unwrap_or_default();
                println!(
                    "[{}] {} ({}){}",
                    o.module,
                    o.target.display(),
                    o.status,
                    bak_info
                );
            }
        }
        Err(e) => {
            eprintln!("Error desenlazando symlinks: {e}");
            std::process::exit(1);
        }
    }
}

fn run_wallpaper(root: &Path, cli: &WallpaperCliArgs, json: bool) {
    let sub = cli.sub.as_str();
    let target = cli.target.as_deref();
    match sub {
        "catalog" => {
            let catalog = wallpaper::build_wallpaper_catalog(root);
            if json {
                println!("{}", catalog.to_json());
            } else {
                println!(
                    "=== NIMBO WALLPAPER CATALOG (activo: '{}', {} items) ===",
                    catalog.current_id,
                    catalog.items.len()
                );
                for e in &catalog.items {
                    println!(
                        "{:<16} | {:<10} | {:<8} | {:<7} | {}",
                        e.id,
                        e.backend.as_str(),
                        e.kind,
                        e.palette.accent_hex,
                        e.title
                    );
                }
            }
        }
        "palette" => {
            let Some(path_or_id) = target else {
                eprintln!("Uso: nimbo wallpaper palette <ruta | we:ID | static:nombre> [--json]");
                std::process::exit(1);
            };
            match wallpaper::extract_wallpaper_palette(root, path_or_id) {
                Ok(pal) => {
                    if json {
                        println!("{}", pal.to_json());
                    } else {
                        println!(
                            "Paleta ({}) -> primary={}, accent={}, dark.base={}, light.base={}",
                            if pal.is_dark { "dark" } else { "light" },
                            pal.primary_hex,
                            pal.accent_hex,
                            pal.dark.base,
                            pal.light.base
                        );
                    }
                }
                Err(e) => {
                    eprintln!("Error extrayendo paleta: {e}");
                    std::process::exit(1);
                }
            }
        }
        "list" | "ls" => {
            if json {
                let catalog = wallpaper::build_wallpaper_catalog(root);
                let items_json = catalog
                    .items
                    .iter()
                    .map(wallpaper::WallpaperEntry::to_json)
                    .collect::<Vec<_>>()
                    .join(",");
                println!("[{items_json}]");
            } else {
                let entries = wallpaper::discover_wallpapers(root);
                println!(
                    "=== NIMBO WALLPAPER ENGINE & STATIC CATALOG ({} items) ===",
                    entries.len()
                );
                for e in &entries {
                    println!(
                        "{:<16} | {:<10} | {:<8} | {}",
                        e.id,
                        e.backend.as_str(),
                        e.kind,
                        e.title
                    );
                }
            }
        }
        "apply" | "set" => {
            let Some(id_or_path) = target else {
                eprintln!(
                    "Uso: nimbo wallpaper apply <we:ID | static:nombre | ruta> [--no-reload] [--no-hooks] [--json]"
                );
                std::process::exit(1);
            };
            match wallpaper::apply_wallpaper_opts(root, id_or_path, !cli.no_reload) {
                Ok(outcome) => {
                    let hook_report = if !cli.no_hooks {
                        Some(hooks::dispatch_side_effect_hooks(
                            root,
                            hooks::HookEvent::WallpaperSet,
                            &[
                                ("NIMBO_WALLPAPER_ID", outcome.id.clone()),
                                ("NIMBO_WALLPAPER_BACKEND", outcome.backend.clone()),
                            ],
                        ))
                    } else {
                        None
                    };
                    if json {
                        println!("{}", outcome.to_json());
                    } else {
                        println!("{}", outcome.message);
                        if let Some(ref rep) = hook_report
                            && let Some(line) = hooks::format_side_effect_summary(rep)
                        {
                            if rep.failed > 0 || rep.timed_out > 0 {
                                eprintln!("  ! {line}");
                            } else {
                                println!("  {line}");
                            }
                        }
                    }
                }
                Err(e) => {
                    eprintln!("Error: {e}");
                    std::process::exit(1);
                }
            }
        }
        "restore" => match wallpaper::restore_wallpaper(root) {
            Ok(outcome) => {
                if json {
                    println!("{}", outcome.to_json());
                } else {
                    println!("Restaurado: {}", outcome.message);
                }
            }
            Err(e) => {
                eprintln!("Error restaurando wallpaper: {e}");
                std::process::exit(1);
            }
        },
        "status" => {
            let st = wallpaper::get_wallpaper_status(root);
            if json {
                println!("{}", st.to_json());
            } else {
                println!("=== NIMBO WALLPAPER ENGINE & STATIC STATUS ===");
                println!("  Waywallen instalado : {}", st.waywallen_installed);
                println!("  Daemon activo (DBus): {}", st.daemon_running);
                println!("  ID en reproducción  : {}", st.current_id);
                println!("  Configurado (nimbo) : {}", st.configured_wallpaper);
                println!("  Política any_window : {}", st.any_window_policy);
                println!("  FPS objetivo        : {}", st.fps);
                println!("  Audio silenciado    : {}", st.manual_muted);
                println!("  Items Workshop (WE) : {}", st.workshop_count);
                println!("  Items Estáticos     : {}", st.static_count);
            }
        }
        "control" | "ctl" => {
            let Some(action) = target else {
                eprintln!(
                    "Uso: nimbo wallpaper control <pause|resume|mute|unmute|rescan|fps> [valor] [--json]"
                );
                std::process::exit(1);
            };
            match wallpaper::control_wallpaper(root, action, cli.extra.as_deref()) {
                Ok(outcome) => {
                    if json {
                        println!("{}", outcome.to_json());
                    } else {
                        println!("{}", outcome.message);
                    }
                }
                Err(e) => {
                    eprintln!("Error en control de wallpaper: {e}");
                    std::process::exit(1);
                }
            }
        }
        "stop" => {
            wallpaper::stop_waywallen_engine();
            let msg = "Motor headless Waywallen detenido.";
            if json {
                println!("{{\"ok\":true,\"message\":\"{}\"}}", json_escape(msg));
            } else {
                println!("{msg}");
            }
        }
        "enforce-thermal" => match wallpaper::enforce_waywallen_thermal_policy() {
            Ok(()) => {
                let msg = "Política térmica de Waywallen (any_window=none, D-Bus reactivo, hide_tray=true) aplicada.";
                if json {
                    println!("{{\"ok\":true,\"message\":\"{}\"}}", json_escape(msg));
                } else {
                    println!("{msg}");
                }
            }
            Err(e) => {
                eprintln!("Error: {e}");
                std::process::exit(1);
            }
        },
        "--help" | "-h" | "help" => {
            println!("Subcomandos de nimbo wallpaper:");
            println!("  nimbo wallpaper catalog [--json]                        Catálogo unificado Waywallen + estáticos");
            println!("  nimbo wallpaper status [--json]                         Estado en vivo de Waywallen D-Bus + conteos");
            println!("  nimbo wallpaper apply <id|ruta> [--no-reload] [--json]  Aplica escena Waywallen o fondo estático");
            println!("  nimbo wallpaper restore [--json]                        Restaura el fondo persistido en inicio de sesión");
            println!("  nimbo wallpaper control <pause|resume|mute|unmute|rescan|fps> [val] [--json]");
            println!("  nimbo wallpaper palette <ruta|id> [--json]              Extrae acento y rampas dark/light");
            println!("  nimbo wallpaper stop [--json]                           Detiene el motor headless Waywallen");
            println!("  nimbo wallpaper enforce-thermal [--json]                Aplica política térmica D-Bus reactiva");
        }
        other => {
            eprintln!(
                "Subcomando de wallpaper desconocido: '{other}'. Usa catalog, status, apply, restore, control, palette, list, stop o enforce-thermal."
            );
            std::process::exit(1);
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct ThemeSchemeOutcome {
    mode: &'static str,
    color_scheme: String,
    dynamic_colors: bool,
    theme: String,
    accent: String,
    configured_accent: String,
    reloaded: bool,
    label: Option<&'static str>,
    palette: wallpaper::WallpaperPalette,
}

impl ThemeSchemeOutcome {
    fn to_json(&self) -> String {
        format!(
            "{{\"ok\":true,\"mode\":\"{}\",\"color_scheme\":\"{}\",\"dynamic_colors\":{},\"theme\":\"{}\",\"accent\":\"{}\",\"configured_accent\":\"{}\",\"reloaded\":{},\"palette\":{}}}",
            json_escape(self.mode),
            json_escape(&self.color_scheme),
            self.dynamic_colors,
            json_escape(&self.theme),
            json_escape(&self.accent),
            json_escape(&self.configured_accent),
            self.reloaded,
            self.palette.to_json(),
        )
    }
}

fn apply_theme_scheme(
    root: &Path,
    target_raw: &str,
    reload: bool,
    sync_satellites: bool,
) -> Result<ThemeSchemeOutcome, String> {
    let norm = target_raw.trim().to_ascii_lowercase();
    let mode: &'static str;
    let label: Option<&'static str>;

    match norm.as_str() {
        "dynamic" | "wallpaper" => {
            theme::set_config_key_opts(root, "appearance.dynamic_colors", "true", false)?;
            #[cfg(not(test))]
            {
                let cur = theme::load_nimbo_config(root);
                if !cur.wallpaper.trim().is_empty()
                    && let Ok(pal) = wallpaper::extract_wallpaper_palette(root, &cur.wallpaper)
                {
                    let _ =
                        theme::set_config_key_opts(root, "appearance.accent", &pal.accent_hex, false);
                }
            }
            mode = "dynamic";
            label = None;
        }
        "custom" => {
            theme::set_config_key_opts(root, "appearance.dynamic_colors", "false", false)?;
            theme::set_config_key_opts(root, "appearance.color_scheme", "custom", false)?;
            mode = "custom";
            label = None;
        }
        other => {
            let Some(spec) = wallpaper::find_curated_scheme(other) else {
                let valid = wallpaper::list_curated_schemes()
                    .iter()
                    .map(|s| s.id)
                    .collect::<Vec<_>>()
                    .join(", ");
                return Err(format!(
                    "Esquema de color desconocido '{target_raw}'. Opciones válidas: dynamic, wallpaper, custom, {valid}"
                ));
            };
            theme::set_config_key_opts(root, "appearance.dynamic_colors", "false", false)?;
            theme::set_config_key_opts(root, "appearance.color_scheme", spec.id, false)?;
            mode = "curated";
            label = Some(spec.label);
        }
    }

    let cfg = theme::load_nimbo_config(root);
    let pal = wallpaper::palette_for_config(root);
    if sync_satellites {
        let _ = wallpaper::sync_satellite_apps_for_config(root);
        wallpaper::sync_hyprland_borders_for_palette(&pal);
    }
    if reload {
        theme::notify_quickshell_reload(root);
    }

    Ok(ThemeSchemeOutcome {
        mode,
        color_scheme: cfg.color_scheme,
        dynamic_colors: cfg.dynamic_colors,
        theme: cfg.theme,
        accent: pal.accent_hex.clone(),
        configured_accent: cfg.accent,
        reloaded: reload,
        label,
        palette: pal,
    })
}

fn sync_appearance_side_effects(
    root: &Path,
    entry: &schema::SchemaEntry,
    run_hooks: bool,
) -> Option<hooks::HookDispatchReport> {
    if entry.section == "appearance"
        && matches!(
            entry.key,
            "color_scheme" | "dynamic_colors" | "accent" | "theme"
        )
    {
        let pal = wallpaper::palette_for_config(root);
        let _ = wallpaper::sync_satellite_apps_for_config(root);
        wallpaper::sync_hyprland_borders_for_palette(&pal);
        if run_hooks {
            return Some(hooks::dispatch_side_effect_hooks(
                root,
                hooks::HookEvent::ThemeSet,
                &[("NIMBO_THEME_TRIGGER", "config".to_string())],
            ));
        }
    }
    None
}

fn print_side_effect_hook_summary(report: &Option<hooks::HookDispatchReport>) {
    if let Some(rep) = report
        && let Some(line) = hooks::format_side_effect_summary(rep)
    {
        if rep.failed > 0 || rep.timed_out > 0 {
            eprintln!("  ! {line}");
        } else {
            println!("  {line}");
        }
    }
}

fn run_theme(root: &Path, cli: &ThemeCliArgs, json: bool) {
    let sub = cli.sub.as_str();
    let val = cli.val.as_deref();
    let explain = cli.explain;
    let reload = !cli.no_reload;

    if explain && sub == "status" {
        let report = theme::explain_nimbo_config(root);
        if json {
            println!("{}", report.to_json());
        } else {
            println!("{}", report.to_human_report());
        }
        return;
    }

    let mut cfg = theme::load_nimbo_config(root);
    match sub {
        "status" => {
            if json {
                println!("{}", cfg.to_json());
            } else {
                println!("=== NIMBO DESIGN & BAR STATE ===");
                println!("  Tema          : {}", cfg.theme);
                println!("  Color dinámico: {}", cfg.dynamic_colors);
                println!("  Esquema color : {}", cfg.color_scheme);
                println!("  Color acento  : {}", cfg.accent);
                println!("  Radio ventana : {} px", cfg.window_radius);
                println!("  Posición barra: {}", cfg.bar_position);
                println!("  Comportamiento: {}", cfg.bar_behavior);
                println!("  Selector isla : {}", cfg.island_selector);
                println!("  Puntos apps   : {}", cfg.open_app_dots);
                println!("  Burbuja curva : {}", cfg.elevated_bubble);
                println!("  Reloj 24h     : {}", cfg.clock_24h);
                println!("  Fondo activo  : {}", cfg.wallpaper);
            }
            return;
        }
        "scheme" | "schemes" => {
            match val {
                None | Some("list") | Some("ls") => {
                    let schemes = wallpaper::list_curated_schemes();
                    if json {
                        let schemes_json = schemes
                            .iter()
                            .copied()
                            .map(wallpaper::CuratedSchemeSpec::to_json)
                            .collect::<Vec<_>>()
                            .join(",");
                        println!(
                            "{{\"current\":{{\"dynamic_colors\":{},\"color_scheme\":\"{}\",\"theme\":\"{}\",\"accent\":\"{}\"}},\"schemes\":[{}]}}",
                            cfg.dynamic_colors,
                            json_escape(&cfg.color_scheme),
                            json_escape(&cfg.theme),
                            json_escape(&cfg.accent),
                            schemes_json
                        );
                    } else {
                        let active_mode = if cfg.dynamic_colors {
                            "dynamic (fondo)"
                        } else if cfg.color_scheme == "custom" {
                            "custom (acento manual)"
                        } else {
                            cfg.color_scheme.as_str()
                        };
                        println!(
                            "=== NIMBO CURATED COLOR SCHEMES (activo: {active_mode}, polaridad: {}) ===",
                            cfg.theme
                        );
                        for s in schemes {
                            let mark = if !cfg.dynamic_colors && cfg.color_scheme == s.id {
                                "*"
                            } else {
                                " "
                            };
                            println!(
                                " {mark} {:<13} | {:<14} | {:<21} | accent={} | primary={}",
                                s.id, s.label, s.subtitle, s.accent, s.primary
                            );
                        }
                        println!(
                            "\nModos especiales: 'dynamic' / 'wallpaper' (deriva del fondo) | 'custom' (usa appearance.accent)."
                        );
                    }
                }
                Some(target) => match apply_theme_scheme(root, target, reload, true) {
                    Ok(outcome) => {
                        let hook_report = if !cli.no_hooks {
                            Some(hooks::dispatch_side_effect_hooks(
                                root,
                                hooks::HookEvent::ThemeSet,
                                &[("NIMBO_THEME_TRIGGER", "scheme".to_string())],
                            ))
                        } else {
                            None
                        };
                        if json {
                            println!("{}", outcome.to_json());
                        } else {
                            match outcome.mode {
                                "dynamic" => println!(
                                    "Modo dinámico de fondo activado (tema={}, acento={}, dynamic_colors=true).",
                                    outcome.theme, outcome.accent
                                ),
                                "custom" => println!(
                                    "Modo de acento manual activado (color_scheme=custom, tema={}, acento={}, dynamic_colors=false).",
                                    outcome.theme, outcome.accent
                                ),
                                _ => println!(
                                    "Esquema curado aplicado: {} ({}, tema={}, acento={}, dynamic_colors=false).",
                                    outcome.label.unwrap_or(&outcome.color_scheme),
                                    outcome.color_scheme,
                                    outcome.theme,
                                    outcome.accent
                                ),
                            }
                            print_side_effect_hook_summary(&hook_report);
                        }
                    }
                    Err(e) => {
                        eprintln!("{e}");
                        std::process::exit(1);
                    }
                },
            }
            return;
        }
        "light" | "claro" => cfg.theme = "light".to_string(),
        "dark" | "oscuro" => cfg.theme = "dark".to_string(),
        "toggle" => {
            cfg.theme = if cfg.theme == "dark" {
                "light".to_string()
            } else {
                "dark".to_string()
            };
        }
        "accent" | "--accent" => {
            let Some(raw_hex) = val else {
                eprintln!("Uso: nimbo theme accent <#RRGGBB>");
                std::process::exit(1);
            };
            let hex = raw_hex.trim().strip_prefix('#').unwrap_or(raw_hex.trim());
            if hex.len() != 6 || !hex.chars().all(|c| c.is_ascii_hexdigit()) {
                eprintln!("Color hexadecimal inválido: '{raw_hex}'. Usa formato #RRGGBB.");
                std::process::exit(1);
            }
            cfg.accent = format!("#{}", hex.to_ascii_uppercase());
        }
        "position" | "pos" => {
            let Some(p) = val else {
                eprintln!("Uso: nimbo theme position <bottom|top|left|right>");
                std::process::exit(1);
            };
            let norm = match p {
                "bottom" | "inferior" => "bottom",
                "top" | "superior" => "top",
                "left" | "izquierda" => "left",
                "right" | "derecha" => "right",
                other => {
                    eprintln!("Posición inválida: '{other}'. Usa bottom, top, left o right.");
                    std::process::exit(1);
                }
            };
            cfg.bar_position = norm.to_string();
        }
        "bubble" => {
            let Some(b) = val else {
                eprintln!("Uso: nimbo theme bubble <on|off>");
                std::process::exit(1);
            };
            cfg.elevated_bubble = matches!(b, "on" | "true" | "1");
        }
        "sync-apps" | "sync" => {
            let written = wallpaper::sync_satellite_apps_for_config(root);
            let pal = wallpaper::palette_for_config(root);
            wallpaper::sync_hyprland_borders_for_palette(&pal);
            let hook_report = if !cli.no_hooks {
                Some(hooks::dispatch_side_effect_hooks(
                    root,
                    hooks::HookEvent::ThemeSet,
                    &[("NIMBO_THEME_TRIGGER", "sync-apps".to_string())],
                ))
            } else {
                None
            };
            if json {
                let items = written
                    .iter()
                    .map(|p| format!("\"{}\"", json_escape(&p.to_string_lossy())))
                    .collect::<Vec<_>>()
                    .join(",");
                println!("{{\"synced\":[{items}]}}");
            } else {
                println!(
                    "Paletas satélite Nimbo sincronizadas ({} archivos):",
                    written.len()
                );
                for p in &written {
                    println!("  - {}", p.display());
                }
                print_side_effect_hook_summary(&hook_report);
            }
            return;
        }
        "--help" | "-h" | "help" => {
            println!("Subcomandos de nimbo theme:");
            println!("  nimbo theme status [--explain] [--json]");
            println!("  nimbo theme scheme <list|nombre|dynamic|custom> [--no-reload] [--no-hooks] [--json]");
            println!("  nimbo theme <light|dark|toggle|accent #RRGGBB|position pos|bubble on|off|sync-apps> [--no-reload] [--no-hooks] [--json]");
            return;
        }
        other => {
            eprintln!(
                "Subcomando desconocido: '{other}'. Usa status [--explain], scheme <list|nombre>, light, dark, toggle, accent, position, bubble o sync-apps."
            );
            std::process::exit(1);
        }
    }

    if let Err(e) = theme::save_nimbo_config_opts(root, &cfg, false) {
        eprintln!("{e}");
        std::process::exit(1);
    }
    let _ = wallpaper::sync_satellite_apps_for_config(root);
    let pal = wallpaper::palette_for_config(root);
    wallpaper::sync_hyprland_borders_for_palette(&pal);
    if reload {
        theme::notify_quickshell_reload(root);
    }
    let hook_report = if !cli.no_hooks
        && matches!(
            sub,
            "light" | "claro" | "dark" | "oscuro" | "toggle" | "accent" | "--accent"
        ) {
        Some(hooks::dispatch_side_effect_hooks(
            root,
            hooks::HookEvent::ThemeSet,
            &[("NIMBO_THEME_TRIGGER", sub.to_string())],
        ))
    } else {
        None
    };
    if json {
        println!("{}", cfg.to_json());
    } else {
        println!(
            "Configuración Nimbo actualizada (tema={}, esquema={}, acento={}, barra={}, burbuja_curva={}).",
            cfg.theme, cfg.color_scheme, cfg.accent, cfg.bar_position, cfg.elevated_bubble
        );
        print_side_effect_hook_summary(&hook_report);
    }
}

fn maybe_sync_app_entry(
    entry: &schema::SchemaEntry,
    value: &str,
) -> Option<theme::DefaultAppSyncReport> {
    if entry.section == "apps"
        && matches!(entry.key, "browser" | "files" | "terminal" | "code")
        && !value.trim().is_empty()
    {
        Some(theme::sync_default_app_system(entry.key, value, None))
    } else {
        None
    }
}

fn print_config_mutation_output(
    entry: &schema::SchemaEntry,
    value: &str,
    default_opt: Option<&str>,
    reload: bool,
    app_sync: &Option<theme::DefaultAppSyncReport>,
    hook_report: &Option<hooks::HookDispatchReport>,
    json: bool,
) {
    if json {
        let def_frag = match default_opt {
            Some(d) => format!(",\"default\":\"{}\"", json_escape(d)),
            None => String::new(),
        };
        let sync_frag = match app_sync {
            Some(rep) => format!(",\"app_sync\":{}", rep.to_json()),
            None => String::new(),
        };
        println!(
            "{{\"ok\":true,\"id\":\"{}\",\"section\":\"{}\",\"key\":\"{}\",\"value\":\"{}\"{},\"reloaded\":{}{}}}",
            json_escape(&entry.scoped_id()),
            json_escape(entry.section),
            json_escape(entry.key),
            json_escape(value),
            def_frag,
            reload,
            sync_frag
        );
        return;
    }
    if default_opt.is_some() {
        println!("{} = {} (restaurado a default)", entry.scoped_id(), value);
    } else {
        println!("{} = {}", entry.scoped_id(), value);
    }
    if let Some(rep) = app_sync {
        println!(
            "  apps sync: slot={} · desktop={} · mime={} · hypr_vars={} · env={}",
            rep.slot,
            rep.desktop_id.as_deref().unwrap_or("—"),
            rep.mime_updated,
            rep.hypr_vars_updated,
            rep.env_updated
        );
        if let Some(ref note) = rep.note {
            eprintln!("  ! {note}");
        }
    }
    print_side_effect_hook_summary(hook_report);
}

fn run_config(root: &Path, cli: &ConfigCliArgs, json: bool) {
    match cli.sub.as_str() {
        "list" | "ls" => {
            let report = theme::resolve_all_schema_keys(root);
            if json {
                println!("{}", report.to_json(cli.explain));
                return;
            }
            if cli.explain {
                println!(
                    "=== NIMBO DECLARATIVE CONFIG SCHEMA ({} claves, 3 capas) ===",
                    report.items.len()
                );
                println!("  [1] defaults.conf : {}", report.explain_meta.defaults_path.display());
                println!("  [2] nimbo.conf    : {}", report.explain_meta.user_path.display());
                println!("  [3] session.json  : {}\n", report.explain_meta.session_path.display());
                for it in &report.items {
                    println!(
                        "  {:<36} | {:<18} | {:<9} | {:<13} | {}",
                        it.entry.scoped_id(),
                        it.value,
                        it.entry.kind.as_str(),
                        it.source,
                        it.entry.description
                    );
                }
            } else {
                for it in &report.items {
                    println!("{} = {}", it.entry.scoped_id(), it.value);
                }
            }
        }
        "get" => {
            let Some(ref key_q) = cli.key else {
                eprintln!("Uso: nimbo config get <section.key> [--explain] [--json]");
                std::process::exit(1);
            };
            match theme::get_schema_key(root, key_q) {
                Ok((_, resolved)) => {
                    if json {
                        println!("{}", resolved.to_json(cli.explain));
                    } else if cli.explain {
                        println!(
                            "{} = {}  (tipo: {}, origen: {}, default: '{}') — {}",
                            resolved.entry.scoped_id(),
                            resolved.value,
                            resolved.entry.kind.as_str(),
                            resolved.source,
                            resolved.entry.default,
                            resolved.entry.description
                        );
                    } else {
                        println!("{}", resolved.value);
                    }
                }
                Err(e) => {
                    eprintln!("{e}");
                    std::process::exit(1);
                }
            }
        }
        "set" => {
            let (Some(key_q), Some(raw_v)) = (cli.key.as_deref(), cli.val.as_deref()) else {
                eprintln!(
                    "Uso: nimbo config set <section.key> <valor> [--no-reload] [--no-hooks] [--json]"
                );
                std::process::exit(1);
            };
            let reload = !cli.no_reload;
            match theme::set_config_key_opts(root, key_q, raw_v, false) {
                Ok((entry, norm)) => {
                    let app_sync = maybe_sync_app_entry(entry, &norm);
                    let hook_report = sync_appearance_side_effects(root, entry, !cli.no_hooks);
                    if reload {
                        theme::notify_quickshell_reload(root);
                    }
                    print_config_mutation_output(
                        entry,
                        &norm,
                        None,
                        reload,
                        &app_sync,
                        &hook_report,
                        json,
                    );
                }
                Err(e) => {
                    eprintln!("{e}");
                    std::process::exit(1);
                }
            }
        }
        "reset" => {
            let Some(key_q) = cli.key.as_deref() else {
                eprintln!("Uso: nimbo config reset <section.key> [--no-reload] [--no-hooks] [--json]");
                std::process::exit(1);
            };
            let reload = !cli.no_reload;
            match theme::reset_config_key_opts(root, key_q, false) {
                Ok((entry, restored)) => {
                    let app_sync = maybe_sync_app_entry(entry, &restored);
                    let hook_report = sync_appearance_side_effects(root, entry, !cli.no_hooks);
                    if reload {
                        theme::notify_quickshell_reload(root);
                    }
                    print_config_mutation_output(
                        entry,
                        &restored,
                        Some(entry.default),
                        reload,
                        &app_sync,
                        &hook_report,
                        json,
                    );
                }
                Err(e) => {
                    eprintln!("{e}");
                    std::process::exit(1);
                }
            }
        }
        "sync-apps" => {
            let mut reports: Vec<theme::DefaultAppSyncReport> = Vec::new();
            if let (Some(slot), Some(cmd)) = (cli.slot.as_deref(), cli.cmd.as_deref()) {
                reports.push(theme::sync_default_app_system(
                    slot,
                    cmd,
                    cli.desktop_hint.as_deref(),
                ));
            } else if let Some(slot_q) = cli.slot.as_deref() {
                let slot_low = slot_q.trim().to_ascii_lowercase();
                let norm_slot = match slot_low.as_str() {
                    "navegador" => "browser",
                    "archivos" => "files",
                    "codigo" | "código" => "code",
                    other => other,
                };
                let schema_key = format!("apps.{norm_slot}");
                match theme::get_schema_key(root, &schema_key) {
                    Ok((_, resolved)) => {
                        reports.push(theme::sync_default_app_system(
                            norm_slot,
                            &resolved.value,
                            cli.desktop_hint.as_deref(),
                        ));
                    }
                    Err(e) => {
                        eprintln!("{e}");
                        std::process::exit(1);
                    }
                }
            } else {
                reports = theme::sync_all_default_apps_from_config(root);
            }

            if json {
                let items: Vec<String> = reports.iter().map(theme::DefaultAppSyncReport::to_json).collect();
                println!("{{\"ok\":true,\"items\":[{}]}}", items.join(","));
            } else {
                for r in &reports {
                    println!(
                        "  {:<8} : cmd='{}' · desktop={} · mime={} · hypr_vars={} · env={}",
                        r.slot,
                        r.command,
                        r.desktop_id.as_deref().unwrap_or("—"),
                        r.mime_updated,
                        r.hypr_vars_updated,
                        r.env_updated
                    );
                    if let Some(ref note) = r.note {
                        eprintln!("    ! {note}");
                    }
                }
            }
        }
        "--help" | "-h" | "help" => {
            println!("Subcomandos de nimbo config (esquema declarativo {} claves):", schema::NIMBO_SCHEMA.len());
            println!("  nimbo config list [--explain] [--json]");
            println!("  nimbo config get <section.key> [--explain] [--json]");
            println!("  nimbo config set <section.key> <valor> [--no-reload] [--json]");
            println!("  nimbo config reset <section.key> [--no-reload] [--json]");
            println!("  nimbo config refresh [--dry-run] [--no-backup] [--no-reload] [--sync-apps] [--json]");
            println!("  nimbo config sync-apps [--slot <browser|files|terminal|code>] [--json]");
        }
        other => {
            eprintln!(
                "Subcomando de config desconocido: '{other}'. Usa list, get, set, reset, refresh o sync-apps."
            );
            std::process::exit(1);
        }
    }
}

fn run_gpu(sub: &str, json: bool) {
    let report = thermal::resolve_gpu_topology();
    match sub {
        "status" => {
            if json {
                println!("{}", report.to_status_json());
                return;
            }
            println!(
                "=== NIMBO DETERMINISTIC PCI GPU TOPOLOGY ({}) ===",
                if report.hybrid {
                    "HÍBRIDO iGPU + dGPU"
                } else {
                    "GPU ÚNICA"
                }
            );
            println!("  AQ_DRM_DEVICES : {}", report.aq_drm_devices);
            for d in &report.devices {
                println!(
                    "  [{:<9}] {} -> {} | PCI {} ({}) | {} | runtime={} (D3cold={})",
                    d.role,
                    d.card_name,
                    d.by_path_card,
                    d.pci_slot,
                    d.vendor,
                    d.model,
                    d.runtime_status,
                    d.d3cold
                );
            }
        }
        "drm-env" | "env" => {
            if json {
                println!("{}", report.to_drm_env_json());
            } else {
                println!("AQ_DRM_DEVICES={}", report.aq_drm_devices);
            }
        }
        "--help" | "-h" | "help" => {
            println!("Subcomandos de nimbo gpu:");
            println!("  nimbo gpu status [--json]   Topología PCI /dev/dri/by-path sin despertar D3cold");
            println!("  nimbo gpu drm-env [--json]  Cadena determinista AQ_DRM_DEVICES (iGPU primero)");
        }
        other => {
            eprintln!("Subcomando de gpu desconocido: '{other}'. Usa status o drm-env.");
            std::process::exit(1);
        }
    }
}

fn run_picker(root: &Path, cli: &PickerCliArgs, json: bool) {
    match cli.sub.as_str() {
        "clipboard" | "clip" => {
            let limit = cli.limit.unwrap_or(60);
            let report = picker::load_clipboard(limit);
            if json {
                println!("{}", report.to_json());
                return;
            }
            println!(
                "=== NIMBO PICKER CLIPBOARD ({} items, {} miniaturas nuevas) ===",
                report.items.len(),
                report.decoded_now
            );
            for it in &report.items {
                let pin_tag = if it.pinned { "[PIN] " } else { "" };
                println!(
                    "  #{:<6} | {:<6} | {}{}",
                    it.id, it.kind, pin_tag, it.preview
                );
            }
        }
        "emojis" | "emoji" => {
            let limit = cli.limit.unwrap_or(168);
            let report = picker::load_emojis(root, cli.query.as_deref(), limit);
            if json {
                println!("{}", report.to_json());
                return;
            }
            for it in &report.items {
                println!("{}  {} ({})", it.ch, it.name, it.codepoint);
            }
        }
        "--help" | "-h" | "help" => {
            println!("Subcomandos de nimbo picker:");
            println!("  nimbo picker clipboard [--limit N] [--json]       Historial cliphist + miniaturas en caché");
            println!("  nimbo picker emojis [query] [--limit N] [--json]  Búsqueda rápida sobre emojis.txt + recientes");
        }
        other => {
            eprintln!("Subcomando de picker desconocido: '{other}'. Usa clipboard o emojis.");
            std::process::exit(1);
        }
    }
}

fn run_sound_fx(root: &Path, cli: &SoundFxCliArgs, json: bool) {
    match cli.sub.as_str() {
        "play" => {
            match notify_sfx::play_sound_fx(
                root,
                &cli.preset,
                cli.volume,
                cli.custom.as_deref(),
                cli.critical,
                cli.sync,
            ) {
                Ok(outcome) => {
                    if json {
                        println!("{}", outcome.to_json());
                    } else {
                        match outcome {
                            notify_sfx::PlayOutcome::Muted => {
                                println!("Sonido omitido (silenciado: volume=0).");
                            }
                            notify_sfx::PlayOutcome::Played {
                                resolved_id,
                                path,
                                backend,
                                volume,
                                ..
                            } => {
                                println!(
                                    "Reproduciendo '{}' ({}) vía {} [vol={}%]",
                                    resolved_id,
                                    path.display(),
                                    backend,
                                    volume
                                );
                            }
                        }
                    }
                }
                Err(e) => {
                    eprintln!("{e}");
                    std::process::exit(1);
                }
            }
        }
        "list" | "ls" => match notify_sfx::ensure_all_presets() {
            Ok(report) => {
                if json {
                    let arr = report
                        .items
                        .iter()
                        .map(notify_sfx::SoundPresetInfo::to_json)
                        .collect::<Vec<_>>()
                        .join(",");
                    println!("[{arr}]");
                    return;
                }
                println!(
                    "=== NIMBO NOTIFICATION SOUND FX ({} presets en {}) ===",
                    report.items.len(),
                    report.dir.display()
                );
                for it in &report.items {
                    println!(
                        "  {:<10} | {:<10} | {} ({})",
                        it.id,
                        it.label,
                        it.description,
                        it.path.display()
                    );
                }
            }
            Err(e) => {
                eprintln!("{e}");
                std::process::exit(1);
            }
        },
        "ensure" => match notify_sfx::ensure_all_presets() {
            Ok(report) => {
                if json {
                    println!("{}", report.to_json());
                } else {
                    println!(
                        "Presets WAV listos en {} ({}/{} generados ahora).",
                        report.dir.display(),
                        report.generated_count,
                        report.items.len()
                    );
                }
            }
            Err(e) => {
                eprintln!("{e}");
                std::process::exit(1);
            }
        },
        "help" | "--help" | "-h" => {
            println!("Subcomandos de nimbo sound-fx:");
            println!(
                "  nimbo sound-fx play [preset] [--volume <0..100>] [--custom <ruta>] [--critical] [--sync] [--json]"
            );
            println!(
                "  nimbo sound-fx list [--json]     Asegura y lista los 6 tonos WAV sintetizados en $XDG_RUNTIME_DIR"
            );
            println!(
                "  nimbo sound-fx ensure [--json]   Pre-genera atómicamente los 6 archivos WAV si faltan"
            );
        }
        other => {
            eprintln!(
                "Subcomando de sound-fx desconocido: '{other}'. Usa play, list o ensure."
            );
            std::process::exit(1);
        }
    }
}

fn exit_biometric_err(json: bool, msg: &str) -> ! {
    if json {
        println!(
            "{{\"ok\":false,\"error\":true,\"message\":\"{}\"}}",
            json_escape(msg)
        );
    } else {
        eprintln!("{msg}");
    }
    std::process::exit(1);
}

fn emit_biometric_outcome(outcome: &biometric::BiometricActionOutcome, json: bool) {
    if json {
        println!("{}", outcome.to_json());
    } else {
        println!("{}", outcome.message);
        for c in &outcome.commands {
            println!("  cmd: {c}");
        }
    }
    if !outcome.ok {
        std::process::exit(1);
    }
}

fn require_biometric_kind(cli: &BiometricCliArgs, usage: &str, json: bool) -> biometric::BiometricKind {
    let Some(raw) = cli.kind.as_deref() else {
        exit_biometric_err(json, usage);
    };
    match biometric::BiometricKind::parse(raw) {
        Ok(k) => k,
        Err(e) => exit_biometric_err(json, &e),
    }
}

fn run_biometric(root: &Path, cli: &BiometricCliArgs, json: bool) {
    match cli.sub.as_str() {
        "status" => {
            let report = biometric::probe_status_report(root);
            if json {
                println!("{}", report.to_json());
                return;
            }
            println!(
                "=== NIMBO BIOMETRIC ({} / {}) ===",
                report.distro_id,
                report.distro_family.as_str()
            );
            println!(
                "  AUR helper : {}",
                report.aur_helper.as_deref().unwrap_or("ninguno")
            );
            println!(
                "  Terminal   : {}",
                report.terminal.as_deref().unwrap_or("ninguna")
            );
            for item in [&report.fprint, &report.howdy] {
                println!(
                    "\n[{}] pkg={} cli={} hw={} enrolled={}({}) conf={} method={}",
                    item.kind.as_str(),
                    item.pkg_installed,
                    item.cli_installed,
                    item.hardware_available,
                    item.enrolled,
                    item.enrolled_count,
                    item.enabled_in_conf,
                    item.install_method
                );
            }
        }
        "enable" | "install" => {
            let kind = require_biometric_kind(
                cli,
                "Uso: nimbo biometric enable <fprint|howdy> [--dry-run] [--no-reload] [--json]",
                json,
            );
            let outcome = biometric::run_enable(root, kind, cli.dry_run, cli.no_reload);
            emit_biometric_outcome(&outcome, json);
        }
        "disable" | "remove" | "uninstall" => {
            let kind = require_biometric_kind(
                cli,
                "Uso: nimbo biometric disable <fprint|howdy> [--keep-pkg] [--dry-run] [--no-reload] [--json]",
                json,
            );
            let outcome =
                biometric::run_disable(root, kind, cli.keep_pkg, cli.dry_run, cli.no_reload);
            emit_biometric_outcome(&outcome, json);
        }
        "enroll" => {
            let kind = require_biometric_kind(
                cli,
                "Uso: nimbo biometric enroll <fprint|howdy> [--dry-run] [--json]",
                json,
            );
            let outcome = biometric::run_enroll(root, kind, cli.dry_run);
            emit_biometric_outcome(&outcome, json);
        }
        "help" | "--help" | "-h" => {
            println!("Subcomandos de nimbo biometric:");
            println!("  nimbo biometric status [--json]");
            println!("  nimbo biometric enable <fprint|howdy> [--dry-run] [--no-reload] [--json]");
            println!("  nimbo biometric disable <fprint|howdy> [--keep-pkg] [--dry-run] [--no-reload] [--json]");
            println!("  nimbo biometric enroll <fprint|howdy> [--dry-run] [--json]");
        }
        other => {
            let msg = format!(
                "Subcomando de biometric desconocido: '{other}'. Usa status, enable, disable o enroll."
            );
            exit_biometric_err(json, &msg);
        }
    }
}

fn run_caps(refresh: bool, json: bool) {
    let report = caps::load_caps(refresh);
    if json {
        println!("{}", report.to_cli_json());
        return;
    }
    println!(
        "=== NIMBO CAPABILITY CACHE (hit={}, fingerprint={}) ===",
        report.cache_hit, report.fingerprint
    );
    println!("  Archivo caché     : {}", report.cache_path.display());
    println!("  wl-copy sensitive : {}", report.wl_copy_sensitive);
    for b in report.binaries.values() {
        let p = b.path.as_deref().unwrap_or("FALTA");
        println!("  {:<16}: {}", b.name, p);
    }
}

fn print_help(bin: &str) {
    println!(
        "{bin} 0.1.0 — Motor CLI nativo de Nimbo"
    );
    println!("Uso:");
    println!(
        "  {bin} doctor [--fix] [--json]       Audita sistema, CPU/iGPU/dGPU, RAM del shell, Btrfs y repara incidencias"
    );
    println!(
        "  {bin} pkgs [modulo|--module <m>] [--raw|--json]"
    );
    println!(
        "                                      Muestra o exporta el plan de paquetes nativos (excluye módulos opcionales por defecto)"
    );
    println!(
        "  {bin} pkgs check [modulo|--module <m>] [--json]"
    );
    println!(
        "                                      Verifica el estado de instalación de los paquetes del manifiesto"
    );
    println!(
        "  {bin} link [--dry-run] [--json]     Enlaza transaccionalmente los módulos de dots/ con rollback"
    );
    println!(
        "  {bin} unlink [--dry-run] [--json]   Desenlaza de forma segura symlinks de repo_root y restaura backups"
    );
    println!(
        "  {bin} config <list|get|set|reset|refresh> [args] [--explain] [--no-reload] [--no-hooks] [--json]"
    );
    println!(
        "                                      Esquema declarativo de {} claves sobre las 3 capas de Nimbo",
        schema::NIMBO_SCHEMA.len()
    );
    println!(
        "  {bin} refresh-config [--dry-run] [--no-backup] [--no-reload] [--sync-apps] [--json]"
    );
    println!(
        "                                      Sincroniza claves nuevas en nimbo.conf y marca bloque usuario en hypr-user.lua"
    );
    println!(
        "  {bin} update [--dry-run|--check] [--no-pull] [--no-build] [--no-link] [--no-refresh] [--no-snapshot] [--no-hooks] [--allow-dirty] [--json]"
    );
    println!(
        "                                      Actualización segura del entorno Nimbo con backup local y snapshots Btrfs"
    );
    println!(
        "  {bin} snapshot <status|list|create|diff|rollback|backups> [opciones] [--json]"
    );
    println!(
        "                                      Gestión integrada de snapshots Btrfs (snapper) y backups XDG locales"
    );
    println!(
        "  {bin} hooks <status|list|init|run|test> [evento] [opciones] [--json]"
    );
    println!(
        "                                      Hooks seguros en ~/.config/nimbo/hooks (theme-set, wallpaper-set, post-update)"
    );
    println!(
        "  {bin} theme status [--explain] [--json]"
    );
    println!(
        "                                      Inspecciona el estado visual y el origen en las 3 capas de configuración"
    );
    println!(
        "  {bin} theme scheme <list|nombre|dynamic|custom> [--no-reload] [--no-hooks] [--json]"
    );
    println!(
        "                                      Lista o aplica esquemas cromáticos curados, modo dinámico o acento manual"
    );
    println!(
        "  {bin} theme [light|dark|toggle|accent <hex>|position <pos>|bubble <on|off>|sync-apps] [--no-reload] [--no-hooks] [--json]"
    );
    println!(
        "                                      Actualiza ~/.config/nimbo/nimbo.conf (materializando en sistemas EROFS)"
    );
    println!(
        "  {bin} wallpaper <catalog|status|apply|restore|control|palette|stop|enforce-thermal> [--no-reload] [--no-hooks] [--json]"
    );
    println!(
        "                                      Gestión unificada de Steam Wallpaper Engine (waywallen) + estáticos"
    );
    println!(
        "  {bin} gpu <status|drm-env> [--json] Topología determinista /dev/dri/by-path preservando D3cold"
    );
    println!(
        "  {bin} picker <clipboard|emojis> [query] [--limit N] [--json]"
    );
    println!(
        "                                      Helper sin estado de miniaturas cliphist en paralelo y emojis"
    );
    println!(
        "  {bin} sound-fx <play|list|ensure> [preset] [--volume 0..100] [--custom ruta] [--critical] [--sync] [--json]"
    );
    println!(
        "                                      Sintetizador procedural WAV 48kHz estéreo y reproductor de notificaciones"
    );
    println!(
        "  {bin} biometric <status|enable|disable|enroll> [fprint|howdy] [--dry-run] [--keep-pkg] [--no-reload] [--json]"
    );
    println!(
        "                                      Ciclo 1:1 de paquetes, hardware y registro biométrico (fprintd / Howdy)"
    );
    println!(
        "  {bin} caps [--refresh] [--json]     Caché en tiempo de arranque de capacidades de binarios en $XDG_RUNTIME_DIR"
    );
    println!(
        "  {bin} spectrum [--bins N] [--fps N] [--frames N] [--raw]"
    );
    println!(
        "                                      Analizador FFT PipeWire en tiempo real (NDJSON sin procesos huérfanos)"
    );
    println!(
        "  {bin} plugins <list|catalog|install|init|enable|disable|validate> [args] [--json]"
    );
    println!(
        "                                      Gestiona plugins QML nativos 100% NimboTheme en ~/.config/nimbo/plugins"
    );
    println!(
        "  {bin} monitor <snapshot|stream|signal|optimize> [opciones] [--json]"
    );
    println!(
        "                                      Telemetría nativa PSI, optimización asistida a 1 clic y control seguro de procesos (alias: sysmon)"
    );
    println!(
        "  {bin} greeter <status|sync|preview|install|uninstall> [--dry-run] [--json]"
    );
    println!(
        "                                      Sincroniza e instala el tema SDDM Qt6 «Marea Viva» de Nimbo"
    );
    println!(
        "  {bin} completions <zsh|bash|fish> [--json]"
    );
    println!(
        "                                      Emite scripts de autocompletado nativo para Zsh, Bash y Fish"
    );
    println!(
        "  {bin} install [--non-interactive] [--dry-run] [--theme dark|light] [--scheme <id>] [--with-greeter]"
    );
    println!(
        "                                      Ejecuta el instalador interactivo TUI guiado o despliegue no interactivo"
    );
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_split_global_json_flag_in_any_position() {
        let (j1, p1) = split_global_json_flag(vec!["theme".into(), "--json".into()]);
        assert!(j1);
        assert_eq!(p1, vec!["theme"]);

        let (j2, p2) =
            split_global_json_flag(vec!["--json".into(), "theme".into(), "status".into()]);
        assert!(j2);
        assert_eq!(p2, vec!["theme", "status"]);

        let (j3, p3) = split_global_json_flag(vec!["wallpaper".into(), "--json".into()]);
        assert!(j3);
        assert_eq!(p3, vec!["wallpaper"]);

        let (j4, p4) = split_global_json_flag(vec!["link".into(), "--dry-run".into()]);
        assert!(!j4);
        assert_eq!(p4, vec!["link", "--dry-run"]);
    }

    #[test]
    fn test_parse_pkgs_args_module_raw_and_check_without_collisions() {
        let a1 = parse_pkgs_args(&["core".into(), "--raw".into()]);
        assert_eq!(
            a1,
            PkgsCliArgs {
                check: false,
                raw: true,
                module: Some("core".into()),
            }
        );

        let a2 = parse_pkgs_args(&["--raw".into(), "shell_ui".into()]);
        assert_eq!(
            a2,
            PkgsCliArgs {
                check: false,
                raw: true,
                module: Some("shell_ui".into()),
            }
        );

        let a3 = parse_pkgs_args(&["check".into()]);
        assert_eq!(
            a3,
            PkgsCliArgs {
                check: true,
                raw: false,
                module: None,
            }
        );

        let a4 = parse_pkgs_args(&["check".into(), "theming".into()]);
        assert_eq!(
            a4,
            PkgsCliArgs {
                check: true,
                raw: false,
                module: Some("theming".into()),
            }
        );

        let a5 = parse_pkgs_args(&["--module".into(), "optional_cli".into()]);
        assert_eq!(
            a5,
            PkgsCliArgs {
                check: false,
                raw: false,
                module: Some("optional_cli".into()),
            }
        );

        let a6 = parse_pkgs_args(&["--check".into(), "--module=optional_cli".into()]);
        assert_eq!(
            a6,
            PkgsCliArgs {
                check: true,
                raw: false,
                module: Some("optional_cli".into()),
            }
        );
    }

    #[test]
    fn test_parse_theme_args_explain_any_order() {
        let t1 = parse_theme_args(&["status".into(), "--explain".into()]);
        assert!(t1.explain);
        assert!(!t1.no_reload);
        assert_eq!(t1.sub, "status");

        let t2 = parse_theme_args(&["--explain".into()]);
        assert!(t2.explain);
        assert_eq!(t2.sub, "status");

        let t3 = parse_theme_args(&["accent".into(), "#F52E3E".into()]);
        assert!(!t3.explain);
        assert_eq!(t3.sub, "accent");
        assert_eq!(t3.val.as_deref(), Some("#F52E3E"));

        let t4 = parse_theme_args(&["scheme".into(), "list".into()]);
        assert!(!t4.no_reload);
        assert_eq!(t4.sub, "scheme");
        assert_eq!(t4.val.as_deref(), Some("list"));

        let t5 = parse_theme_args(&[
            "scheme".into(),
            "catppuccin".into(),
            "--no-reload".into(),
            "--no-hooks".into(),
        ]);
        assert!(t5.no_reload);
        assert!(t5.no_hooks);
        assert_eq!(t5.sub, "scheme");
        assert_eq!(t5.val.as_deref(), Some("catppuccin"));
    }

    #[test]
    fn test_apply_theme_scheme_transitions_and_validation() {
        use std::time::{SystemTime, UNIX_EPOCH};
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = std::env::temp_dir().join(format!(
            "nimbo-main-scheme-test-{}-{nanos}",
            std::process::id()
        ));
        let nimbo_dir = dir.join("dots/nimbo");
        std::fs::create_dir_all(&nimbo_dir).unwrap();
        std::fs::write(
            nimbo_dir.join("nimbo.conf"),
            "appearance {\n    theme = dark\n    dynamic_colors = true\n    color_scheme = custom\n    accent = #DBAE63\n    window_radius = 16\n    wallpaper = we:4331\n}\n\nbar {\n    position = bottom\n    behavior = always\n}\n",
        )
        .unwrap();

        let curated = apply_theme_scheme(&dir, "tokyonight", false, false).expect("tokyonight ok");
        assert_eq!(curated.mode, "curated");
        assert!(!curated.dynamic_colors);
        assert_eq!(curated.color_scheme, "tokyonight");
        assert_eq!(curated.accent, "#7AA2F7");
        assert_eq!(curated.configured_accent, "#DBAE63");

        let custom = apply_theme_scheme(&dir, "custom", false, false).expect("custom ok");
        assert_eq!(custom.mode, "custom");
        assert!(!custom.dynamic_colors);
        assert_eq!(custom.color_scheme, "custom");
        assert_eq!(custom.accent, "#DBAE63");

        let dynamic = apply_theme_scheme(&dir, "wallpaper", false, false).expect("dynamic ok");
        assert_eq!(dynamic.mode, "dynamic");
        assert!(dynamic.dynamic_colors);

        assert!(apply_theme_scheme(&dir, "bogus-scheme", false, false).is_err());

        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_parse_wallpaper_config_and_picker_cli_args() {
        let w1 = parse_wallpaper_args(&[
            "apply".into(),
            "we:4331".into(),
            "--no-reload".into(),
            "--no-hooks".into(),
        ]);
        assert!(w1.no_reload);
        assert!(w1.no_hooks);
        assert_eq!(w1.sub, "apply");
        assert_eq!(w1.target.as_deref(), Some("we:4331"));

        let w2 = parse_wallpaper_args(&["control".into(), "fps".into(), "60".into()]);
        assert!(!w2.no_reload);
        assert!(!w2.no_hooks);
        assert_eq!(w2.sub, "control");
        assert_eq!(w2.target.as_deref(), Some("fps"));
        assert_eq!(w2.extra.as_deref(), Some("60"));

        let c1 = parse_config_args(&[
            "set".into(),
            "appearance.accent".into(),
            "#F52E3E".into(),
            "--no-reload".into(),
            "--no-hooks".into(),
        ]);
        assert!(c1.no_reload);
        assert!(c1.no_hooks);
        assert_eq!(c1.sub, "set");
        assert_eq!(c1.key.as_deref(), Some("appearance.accent"));
        assert_eq!(c1.val.as_deref(), Some("#F52E3E"));

        let c2 = parse_config_args(&[
            "sync-apps".into(),
            "--slot".into(),
            "browser".into(),
            "--cmd".into(),
            "vivaldi-stable".into(),
            "--desktop-hint=vivaldi-stable.desktop".into(),
        ]);
        assert_eq!(c2.sub, "sync-apps");
        assert_eq!(c2.slot.as_deref(), Some("browser"));
        assert_eq!(c2.cmd.as_deref(), Some("vivaldi-stable"));
        assert_eq!(c2.desktop_hint.as_deref(), Some("vivaldi-stable.desktop"));

        let p1 = parse_picker_args(&["emojis".into(), "fuego".into(), "--limit".into(), "5".into()])
            .unwrap();
        assert_eq!(p1.sub, "emojis");
        assert_eq!(p1.query.as_deref(), Some("fuego"));
        assert_eq!(p1.limit, Some(5));

        let p2 = parse_picker_args(&["clipboard".into(), "--limit=12".into()]).unwrap();
        assert_eq!(p2.sub, "clipboard");
        assert_eq!(p2.query, None);
        assert_eq!(p2.limit, Some(12));

        let s1 = parse_sound_fx_args(&[
            "play".into(),
            "urgent".into(),
            "--volume".into(),
            "45".into(),
            "--custom".into(),
            "".into(),
            "--critical".into(),
            "--sync".into(),
        ])
        .unwrap();
        assert_eq!(s1.sub, "play");
        assert_eq!(s1.preset, "urgent");
        assert_eq!(s1.volume, 45);
        assert_eq!(s1.custom.as_deref(), Some(""));
        assert!(s1.critical);
        assert!(s1.sync);

        let s2 = parse_sound_fx_args(&["play".into()]).unwrap();
        assert_eq!(s2.sub, "play");
        assert_eq!(s2.preset, "crystal");
        assert_eq!(s2.volume, 75);
        assert_eq!(s2.custom, None);
        assert!(!s2.critical);
        assert!(!s2.sync);

        assert!(parse_sound_fx_args(&["play".into(), "--volume=120".into()]).is_err());

        let b1 = parse_biometric_args(&[]);
        assert_eq!(b1.sub, "status");
        assert_eq!(b1.kind, None);
        assert!(!b1.dry_run && !b1.no_reload && !b1.keep_pkg);

        let b2 = parse_biometric_args(&[
            "enable".into(),
            "howdy".into(),
            "--dry-run".into(),
            "--no-reload".into(),
        ]);
        assert_eq!(b2.sub, "enable");
        assert_eq!(b2.kind.as_deref(), Some("howdy"));
        assert!(b2.dry_run && b2.no_reload && !b2.keep_pkg);

        let b3 = parse_biometric_args(&[
            "disable".into(),
            "fprint".into(),
            "--keep-pkg".into(),
        ]);
        assert_eq!(b3.sub, "disable");
        assert_eq!(b3.kind.as_deref(), Some("fprint"));
        assert!(b3.keep_pkg && !b3.dry_run);
    }

    #[test]
    fn test_compute_shell_ram_metrics_and_btrfs_detection() {
        let procs = vec![
            thermal::ProcessFootprint {
                pid: 100,
                name: "quickshell".into(),
                cmdline: "quickshell -c nimbo".into(),
                rss_mib: 310.5,
            },
            thermal::ProcessFootprint {
                pid: 101,
                name: "Hyprland".into(),
                cmdline: "Hyprland".into(),
                rss_mib: 110.0,
            },
        ];
        let (qs, total, ok) = compute_shell_ram_metrics(&procs);
        assert!((qs - 310.5).abs() < 0.01);
        assert!((total - 420.5).abs() < 0.01);
        assert!(ok);

        let over = vec![thermal::ProcessFootprint {
            pid: 200,
            name: "quickshell".into(),
            cmdline: "quickshell -c nimbo".into(),
            rss_mib: 512.0,
        }];
        let (qs_over, _, ok_over) = compute_shell_ram_metrics(&over);
        assert!((qs_over - 512.0).abs() < 0.01);
        assert!(!ok_over);

        let mounts_btrfs = "/dev/nvme0n1p2 / btrfs rw,noatime 0 0\ntmpfs /tmp tmpfs rw 0 0\n";
        let mounts_ext4 = "/dev/sda1 / ext4 rw,relatime 0 0\n/dev/sdb1 /home btrfs rw 0 0\n";
        assert!(is_btrfs_root_in_mounts(mounts_btrfs));
        assert!(!is_btrfs_root_in_mounts(mounts_ext4));
    }

    #[test]
    fn test_doctor_audit_and_fix_preserves_existing_nimbo_conf_and_repairs_safely() {
        use std::time::{Duration, UNIX_EPOCH};
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let root = env::temp_dir().join(format!(
            "nimbo-doctor-test-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&root).unwrap();

        let config_nimbo = root.join("config/nimbo");
        let plugins_dir = config_nimbo.join("plugins");
        let state_nimbo = root.join("state/nimbo");
        let shim_dir = root.join("bin/waywallen-hyprctl-shim");
        let shim_hyprctl = shim_dir.join("hyprctl");
        let nimbo_conf = config_nimbo.join("nimbo.conf");
        let defaults_conf = root.join("defaults.conf");
        let dangling_link = root.join("dangling_target");

        fs::write(&defaults_conf, "appearance {\n    theme = dark\n}\n").unwrap();
        fs::create_dir_all(&shim_dir).unwrap();
        fs::write(&shim_hyprctl, "#!/bin/sh\necho ok\n").unwrap();

        #[cfg(unix)]
        std::os::unix::fs::symlink(root.join("nonexistent-target"), &dangling_link).unwrap();

        let links = vec![manifest::LinkSpec {
            module: "broken".into(),
            source: "dots/missing".into(),
            target: dangling_link.to_string_lossy().into_owned(),
        }];

        let paths = DoctorPaths {
            config_nimbo_dir: config_nimbo.clone(),
            plugins_dir: plugins_dir.clone(),
            state_nimbo_dir: state_nimbo.clone(),
            shim_hyprctl: shim_hyprctl.clone(),
            nimbo_conf: nimbo_conf.clone(),
            defaults_conf: defaults_conf.clone(),
        };

        // 1. Primera ejecución sin --fix detecta directorios faltantes, symlink colgante y shim obsoleto
        let now = SystemTime::now();
        let audit_only = audit_and_repair_doctor(&paths, &links, false, now);
        assert!(audit_only.repairs_applied.is_empty());
        assert!(audit_only.issues_found.len() >= 5);
        assert!(
            audit_only
                .issues_found
                .iter()
                .any(|i| i.contains("Shim obsoleto"))
        );
        assert!(!plugins_dir.exists());

        // 2. Ejecución con --fix repara directorios, elimina shim obsoleto y copia defaults.conf -> nimbo.conf
        let fixed = audit_and_repair_doctor(&paths, &links, true, now);
        assert!(config_nimbo.is_dir());
        assert!(plugins_dir.is_dir());
        assert!(state_nimbo.is_dir());
        assert!(!shim_hyprctl.exists());
        assert!(!shim_dir.exists());
        assert_eq!(
            fs::read_to_string(&nimbo_conf).unwrap(),
            "appearance {\n    theme = dark\n}\n"
        );
        assert!(fixed.repairs_applied.len() >= 5);
        assert!(
            fixed
                .repairs_applied
                .iter()
                .any(|r| r.contains("Eliminado shim obsoleto"))
        );

        // 3. Archivo temporal antiguo (>60s) simulado con now adelantado +120s debe eliminarse;
        //    nimbo.conf modificado por usuario JAMÁS se sobrescribe.
        let orphan_tmp = state_nimbo.join("session.json.tmp.9999");
        fs::write(&orphan_tmp, "{}").unwrap();
        let user_conf = "appearance {\n    theme = light\n}\n";
        fs::write(&nimbo_conf, user_conf).unwrap();

        let future_now = SystemTime::now() + Duration::from_secs(120);
        let fixed2 = audit_and_repair_doctor(&paths, &[], true, future_now);
        assert!(!orphan_tmp.exists());
        assert_eq!(fs::read_to_string(&nimbo_conf).unwrap(), user_conf);
        assert!(
            fixed2
                .repairs_applied
                .iter()
                .any(|r| r.contains("session.json.tmp.9999"))
        );

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_parse_plugins_args_subcommands_and_flags() {
        let p1 = plugins::parse_plugins_args(&["list".into()]).unwrap();
        assert_eq!(p1.sub, "list");
        assert_eq!(p1.id, None);
        assert!(!p1.bar);

        let p2 = plugins::parse_plugins_args(&["init".into(), "pomodoro".into(), "--bar".into()])
            .unwrap();
        assert_eq!(p2.sub, "init");
        assert_eq!(p2.id.as_deref(), Some("pomodoro"));
        assert!(p2.bar);

        let p3 = plugins::parse_plugins_args(&[
            "install".into(),
            "world-clock".into(),
            "--enable".into(),
            "--force".into(),
            "--dry-run".into(),
        ])
        .unwrap();
        assert_eq!(p3.sub, "install");
        assert_eq!(p3.target.as_deref(), Some("world-clock"));
        assert!(p3.enable && p3.force && p3.dry_run);

        let p4 = plugins::parse_plugins_args(&["validate".into(), "--strict".into()]).unwrap();
        assert_eq!(p4.sub, "validate");
        assert!(p4.strict);

        let h1 = hooks::parse_hooks_args(&[
            "run".into(),
            "theme-set".into(),
            "--timeout-ms".into(),
            "1500".into(),
            "--dry-run".into(),
        ])
        .unwrap();
        assert_eq!(h1.sub, "run");
        assert_eq!(h1.target.as_deref(), Some("theme-set"));
        assert_eq!(h1.timeout_ms, 1500);
        assert!(h1.dry_run);

        assert!(plugins::parse_plugins_args(&["init".into(), "--bogus".into()]).is_err());

        let ins = installer::parse_install_args(&[
            "--non-interactive".into(),
            "--dry-run".into(),
            "--theme".into(),
            "light".into(),
        ])
        .unwrap();
        assert!(ins.non_interactive);
        assert!(ins.dry_run);
        assert_eq!(ins.theme.as_deref(), Some("light"));
    }

    #[test]
    fn test_parse_link_args_positional_and_flag_modules() {
        let (dry1, mods1) = parse_link_args(&["zsh".into(), "--dry-run".into()]);
        assert!(dry1);
        assert_eq!(mods1, vec!["zsh"]);

        let (dry2, mods2) = parse_link_args(&[
            "-m".into(),
            "hypr".into(),
            "--module=quickshell".into(),
            "kitty".into(),
        ]);
        assert!(!dry2);
        assert_eq!(mods2, vec!["hypr", "quickshell", "kitty"]);
    }
}
