use std::collections::BTreeSet;
use std::env;
use std::fs::{self, OpenOptions};
use std::io::{IsTerminal, Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::caps;
use crate::codec::json_escape;
use crate::completions::{self, CompletionShell};
use crate::greeter::{self, GreeterStatusReport};
use crate::hooks::{self, HookEvent};
use crate::lifecycle::{self, RefreshConfigOpts};
use crate::linker;
use crate::manifest::{self, Manifest};
use crate::plugins::{self, InstallPluginOpts, PLUGIN_CATALOG, PluginListReport};
use crate::snapshot::{self, SnapshotStatusReport};
use crate::system::{self, DistroFamily, PackageAuditSummary, SystemInfo, which_exists};
use crate::theme::{self, ConfigPaths, NimboConfig};
use crate::thermal::{self, GpuTopologyReport};
use crate::wallpaper::{self, CURATED_SCHEMES};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct InstallCliArgs {
    pub dry_run: bool,
    pub non_interactive: bool,
    pub modules: Option<Vec<String>>,
    pub skip_pkgs: bool,
    pub install_pkgs: bool,
    pub skip_link: bool,
    pub skip_refresh: bool,
    pub no_backup: bool,
    pub no_snapshot: bool,
    pub no_reload: bool,
    pub no_completions: bool,
    pub theme: Option<String>,
    pub scheme: Option<String>,
    pub plugins: Option<Vec<String>>,
    pub enable_plugins: bool,
    pub hooks: Option<Vec<String>>,
    pub with_greeter: bool,
    pub detect_apps: Option<bool>,
    pub force: bool,
    pub help: bool,
}

fn split_csv_items(raw: &str) -> Vec<String> {
    raw.split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_string)
        .collect()
}

pub fn parse_install_args(sub_args: &[String]) -> Result<InstallCliArgs, String> {
    let mut out = InstallCliArgs {
        dry_run: false,
        non_interactive: false,
        modules: None,
        skip_pkgs: false,
        install_pkgs: false,
        skip_link: false,
        skip_refresh: false,
        no_backup: false,
        no_snapshot: false,
        no_reload: false,
        no_completions: false,
        theme: None,
        scheme: None,
        plugins: None,
        enable_plugins: false,
        hooks: None,
        with_greeter: false,
        detect_apps: None,
        force: false,
        help: false,
    };

    let mut i = 0usize;
    while i < sub_args.len() {
        let arg = sub_args[i].as_str();
        match arg {
            "--dry-run" | "--check" => out.dry_run = true,
            "--non-interactive" | "--yes" | "-y" => out.non_interactive = true,
            "--skip-pkgs" | "--no-pkgs" => out.skip_pkgs = true,
            "--install-pkgs" => out.install_pkgs = true,
            "--skip-link" | "--no-link" => out.skip_link = true,
            "--skip-refresh" | "--no-refresh" => out.skip_refresh = true,
            "--no-backup" => out.no_backup = true,
            "--no-snapshot" => out.no_snapshot = true,
            "--no-reload" => out.no_reload = true,
            "--no-completions" => out.no_completions = true,
            "--enable-plugins" => out.enable_plugins = true,
            "--with-greeter" => out.with_greeter = true,
            "--detect-apps" => out.detect_apps = Some(true),
            "--no-detect-apps" => out.detect_apps = Some(false),
            "--force" => out.force = true,
            "--help" | "-h" | "help" => out.help = true,
            "--modules" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba una lista separada por comas tras '--modules'".to_string());
                };
                out.modules = Some(split_csv_items(v));
                i += 2;
                continue;
            }
            "--theme" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba 'dark' o 'light' tras '--theme'".to_string());
                };
                out.theme = Some(v.clone());
                i += 2;
                continue;
            }
            "--scheme" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba nombre de esquema tras '--scheme'".to_string());
                };
                out.scheme = Some(v.clone());
                i += 2;
                continue;
            }
            "--plugins" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba lista de plugins tras '--plugins'".to_string());
                };
                out.plugins = Some(split_csv_items(v));
                i += 2;
                continue;
            }
            "--hooks" => {
                let Some(v) = sub_args.get(i + 1) else {
                    return Err("Se esperaba lista de eventos o 'all' tras '--hooks'".to_string());
                };
                out.hooks = Some(split_csv_items(v));
                i += 2;
                continue;
            }
            other => {
                if let Some(v) = other.strip_prefix("--modules=") {
                    out.modules = Some(split_csv_items(v));
                } else if let Some(v) = other.strip_prefix("--theme=") {
                    out.theme = Some(v.to_string());
                } else if let Some(v) = other.strip_prefix("--scheme=") {
                    out.scheme = Some(v.to_string());
                } else if let Some(v) = other.strip_prefix("--plugins=") {
                    out.plugins = Some(split_csv_items(v));
                } else if let Some(v) = other.strip_prefix("--hooks=") {
                    out.hooks = Some(split_csv_items(v));
                } else {
                    return Err(format!("Opción desconocida para install: '{other}'"));
                }
            }
        }
        i += 1;
    }

    Ok(out)
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DetectedApps {
    pub files: String,
    pub terminal: String,
    pub browser: String,
    pub code: String,
    pub music: String,
    pub chat: String,
}

impl DetectedApps {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"files\":\"{}\",\"terminal\":\"{}\",\"browser\":\"{}\",\"code\":\"{}\",\"music\":\"{}\",\"chat\":\"{}\"}}",
            json_escape(&self.files),
            json_escape(&self.terminal),
            json_escape(&self.browser),
            json_escape(&self.code),
            json_escape(&self.music),
            json_escape(&self.chat),
        )
    }

    pub fn summary(&self) -> String {
        let chat_disp = if self.chat.is_empty() {
            "-"
        } else {
            self.chat.as_str()
        };
        format!(
            "archivos={}, terminal={}, web={}, codigo={}, musica={}, chat={chat_disp}",
            self.files, self.terminal, self.browser, self.code, self.music
        )
    }
}

pub fn detect_common_apps_with<F>(
    family: &DistroFamily,
    desktop_env: &str,
    include_cli_suite: bool,
    which_fn: F,
) -> DetectedApps
where
    F: Fn(&str) -> bool,
{
    let desktop_upper = desktop_env.trim().to_ascii_uppercase();

    let terminal = if include_cli_suite || which_fn("kitty") {
        "kitty".to_string()
    } else {
        [
            "alacritty",
            "foot",
            "wezterm",
            "ghostty",
            "konsole",
            "ptyxis",
            "gnome-terminal",
            "xfce4-terminal",
            "xterm",
        ]
        .iter()
        .copied()
        .find(|b| which_fn(b))
        .unwrap_or("kitty")
        .to_string()
    };

    let browser = [
        "firefox",
        "chromium",
        "google-chrome-stable",
        "brave",
        "vivaldi",
        "librewolf",
        "epiphany",
        "falkon",
        "zen-browser",
        "floorp",
    ]
    .iter()
    .copied()
    .find(|b| which_fn(b))
    .unwrap_or("firefox")
    .to_string();

    let file_candidates: &[&str] = if desktop_upper.contains("KDE") {
        &["dolphin", "thunar", "nautilus", "nemo", "pcmanfm"]
    } else if desktop_upper.contains("GNOME") {
        &["nautilus", "thunar", "dolphin", "nemo", "pcmanfm"]
    } else if desktop_upper.contains("XFCE") {
        &["thunar", "dolphin", "nautilus", "nemo", "pcmanfm"]
    } else if matches!(family, DistroFamily::Fedora) {
        &["nautilus", "thunar", "dolphin", "nemo", "pcmanfm"]
    } else {
        &["thunar", "dolphin", "nautilus", "nemo", "pcmanfm"]
    };
    let files = file_candidates
        .iter()
        .copied()
        .find(|b| which_fn(b))
        .map(str::to_string)
        .unwrap_or_else(|| {
            if which_fn("yazi") || include_cli_suite {
                format!("{terminal} -e yazi")
            } else {
                "thunar".to_string()
            }
        });

    let code = if which_fn("vim") {
        format!("{terminal} -e vim")
    } else if which_fn("nvim") {
        format!("{terminal} -e nvim")
    } else if which_fn("code") {
        "code".to_string()
    } else if which_fn("codium") {
        "codium".to_string()
    } else if which_fn("zeditor") {
        "zeditor".to_string()
    } else if which_fn("zed") {
        "zed".to_string()
    } else if which_fn("kate") {
        "kate".to_string()
    } else if which_fn("gnome-text-editor") {
        "gnome-text-editor".to_string()
    } else if which_fn("nano") {
        format!("{terminal} -e nano")
    } else if include_cli_suite {
        format!("{terminal} -e nvim")
    } else {
        format!("{terminal} -e vim")
    };

    let music_candidates: &[&str] = if desktop_upper.contains("KDE") {
        &[
            "elisa",
            "vlc",
            "amberol",
            "rhythmbox",
            "audacious",
            "lollypop",
            "spotify",
            "mpv",
        ]
    } else if desktop_upper.contains("GNOME") || matches!(family, DistroFamily::Fedora) {
        &[
            "rhythmbox",
            "vlc",
            "amberol",
            "elisa",
            "audacious",
            "lollypop",
            "spotify",
            "mpv",
        ]
    } else {
        &[
            "vlc",
            "rhythmbox",
            "elisa",
            "amberol",
            "audacious",
            "lollypop",
            "spotify",
            "mpv",
        ]
    };
    let music = music_candidates
        .iter()
        .copied()
        .find(|b| which_fn(b))
        .unwrap_or("vlc")
        .to_string();

    let chat = [
        "discord",
        "telegram-desktop",
        "Telegram",
        "element-desktop",
        "signal-desktop",
        "vesktop",
    ]
    .iter()
    .copied()
    .find(|b| which_fn(b))
    .unwrap_or("")
    .to_string();

    DetectedApps {
        files,
        terminal,
        browser,
        code,
        music,
        chat,
    }
}

pub fn detect_common_apps(family: &DistroFamily, include_cli_suite: bool) -> DetectedApps {
    let desktop = env::var("XDG_CURRENT_DESKTOP").unwrap_or_default();
    detect_common_apps_with(family, &desktop, include_cli_suite, which_exists)
}

#[derive(Debug, Clone)]
pub struct InstallPreflight {
    pub repo_root: PathBuf,
    pub manifest: Manifest,
    pub sys: SystemInfo,
    pub packages: PackageAuditSummary,
    pub gpu: GpuTopologyReport,
    pub snapshot: SnapshotStatusReport,
    pub greeter: GreeterStatusReport,
    pub total_links: usize,
    pub already_linked: usize,
    pub pending_links: usize,
    pub readonly_repo: bool,
    pub user_conf_existed: bool,
    pub detected_apps: DetectedApps,
    pub current_cfg: NimboConfig,
    pub installed_plugins: PluginListReport,
    pub existing_ready_hooks: usize,
    pub wayland_session: bool,
    pub hyprland_present: bool,
    pub quickshell_present: bool,
    pub git_present: bool,
    pub cargo_present: bool,
}

impl InstallPreflight {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"repo_root\":\"{}\",\"distro\":\"{}\",\"family\":\"{}\",\"pretty_name\":\"{}\",\"kernel\":\"{}\",\"mem_total_mib\":{},\"mem_avail_mib\":{},\"hybrid_gpu\":{},\"btrfs_root\":{},\"btrfs_layout\":\"{}\",\"snapper_writable\":{},\"readonly_repo\":{},\"user_conf_existed\":{},\"detected_apps\":{},\"links_total\":{},\"links_ready\":{},\"links_pending\":{},\"packages_required\":{},\"packages_installed\":{},\"packages_missing_native\":{},\"packages_missing_aur\":{},\"installed_plugins\":{},\"ready_hooks\":{},\"greeter_installed\":{},\"greeter_active\":{},\"wayland_session\":{},\"hyprland_present\":{},\"quickshell_present\":{},\"git_present\":{},\"cargo_present\":{}}}",
            json_escape(&self.repo_root.to_string_lossy()),
            json_escape(&self.sys.distro_id),
            json_escape(self.sys.family.as_str()),
            json_escape(&self.sys.pretty_name),
            json_escape(&self.sys.kernel),
            self.sys.mem_total_mib,
            self.sys.mem_avail_mib,
            self.gpu.hybrid,
            self.snapshot.topology.btrfs_root,
            json_escape(self.snapshot.topology.layout),
            self.snapshot.writable_without_sudo,
            self.readonly_repo,
            self.user_conf_existed,
            self.detected_apps.to_json(),
            self.total_links,
            self.already_linked,
            self.pending_links,
            self.packages.total_required,
            self.packages.total_installed,
            self.packages.missing_native.len(),
            self.packages.missing_aur.len(),
            self.installed_plugins.plugins.len(),
            self.existing_ready_hooks,
            self.greeter.nimbo_installed,
            self.greeter.nimbo_active,
            self.wayland_session,
            self.hyprland_present,
            self.quickshell_present,
            self.git_present,
            self.cargo_present,
        )
    }
}

pub fn collect_preflight(repo_root: &Path) -> Result<InstallPreflight, String> {
    let manifest_path = repo_root.join("manifests/packages.toml");
    let manifest = manifest::load_manifest(&manifest_path)?;
    let sys = system::detect_system();
    let packages = system::audit_manifest_packages(&manifest, &sys.family, None);
    let gpu = thermal::resolve_gpu_topology();
    let snapshot = snapshot::collect_snapshot_status(None);
    let greeter = greeter::collect_greeter_status(repo_root);

    let (total_links, already_linked, pending_links) =
        match linker::apply_links(repo_root, &manifest.links, true) {
            Ok(outcomes) => {
                let total = outcomes.len();
                let ready = outcomes
                    .iter()
                    .filter(|o| o.status.starts_with("OK"))
                    .count();
                (total, ready, total.saturating_sub(ready))
            }
            Err(_) => (manifest.links.len(), 0, manifest.links.len()),
        };

    let readonly_repo = theme::is_path_readonly_or_nix(&repo_root.join("Cargo.toml"))
        || theme::is_path_readonly_or_nix(repo_root);
    let user_conf_existed = ConfigPaths::for_repo(repo_root).user_conf.exists();
    let include_cli_suite = manifest.modules.get("cli_suite").is_some_and(|m| !m.optional);
    let detected_apps = detect_common_apps(&sys.family, include_cli_suite);
    let current_cfg = theme::load_nimbo_config(repo_root);

    let enabled_ids = theme::get_schema_key(repo_root, "widgets.enabled_plugins")
        .map(|(_, r)| plugins::parse_enabled_plugins_csv(&r.value))
        .unwrap_or_default();
    let installed_plugins =
        plugins::scan_plugins_with_enabled(&plugins::default_plugins_dir(), &enabled_ids);

    let hooks_dir = hooks::default_hooks_dir();
    let existing_ready_hooks = HookEvent::ALL
        .iter()
        .map(|ev| {
            hooks::discover_hooks_for_event(&hooks_dir, *ev)
                .into_iter()
                .filter(|h| h.status == "ready")
                .count()
        })
        .sum();

    Ok(InstallPreflight {
        repo_root: repo_root.to_path_buf(),
        manifest,
        sys,
        packages,
        gpu,
        snapshot,
        greeter,
        total_links,
        already_linked,
        pending_links,
        readonly_repo,
        user_conf_existed,
        detected_apps,
        current_cfg,
        installed_plugins,
        existing_ready_hooks,
        wayland_session: env::var_os("WAYLAND_DISPLAY").is_some(),
        hyprland_present: which_exists("Hyprland"),
        quickshell_present: which_exists("quickshell"),
        git_present: which_exists("git"),
        cargo_present: which_exists("cargo"),
    })
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct InstallPlan {
    pub selected_modules: Vec<String>,
    pub install_packages: bool,
    pub apply_links: bool,
    pub refresh_config: bool,
    pub apply_detected_apps: bool,
    pub detected_apps: DetectedApps,
    pub create_backup: bool,
    pub create_btrfs_snapshot: bool,
    pub theme_polarity: String, // "dark" | "light"
    pub color_mode: String,     // "dynamic" | "custom" | curated scheme id
    pub selected_plugins: Vec<String>,
    pub enable_plugins: bool,
    pub selected_hooks: Vec<String>,
    pub sync_satellites: bool,
    pub reload_shell: bool,
    pub refresh_completions: bool,
    pub install_sddm_greeter: bool,
    pub force: bool,
}

impl InstallPlan {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"selected_modules\":{},\"install_packages\":{},\"apply_links\":{},\"refresh_config\":{},\"apply_detected_apps\":{},\"detected_apps\":{},\"create_backup\":{},\"create_btrfs_snapshot\":{},\"theme_polarity\":\"{}\",\"color_mode\":\"{}\",\"selected_plugins\":{},\"enable_plugins\":{},\"selected_hooks\":{},\"sync_satellites\":{},\"reload_shell\":{},\"refresh_completions\":{},\"install_sddm_greeter\":{},\"force\":{}}}",
            json_str_array(&self.selected_modules),
            self.install_packages,
            self.apply_links,
            self.refresh_config,
            self.apply_detected_apps,
            self.detected_apps.to_json(),
            self.create_backup,
            self.create_btrfs_snapshot,
            json_escape(&self.theme_polarity),
            json_escape(&self.color_mode),
            json_str_array(&self.selected_plugins),
            self.enable_plugins,
            json_str_array(&self.selected_hooks),
            self.sync_satellites,
            self.reload_shell,
            self.refresh_completions,
            self.install_sddm_greeter,
            self.force,
        )
    }
}

pub fn normalize_scheme_choice(raw: &str) -> Result<String, String> {
    let low = raw.trim().to_ascii_lowercase();
    match low.as_str() {
        "dynamic" | "wallpaper" => Ok("dynamic".to_string()),
        "custom" => Ok("custom".to_string()),
        other => {
            if let Some(spec) = wallpaper::find_curated_scheme(other) {
                Ok(spec.id.to_string())
            } else {
                let valid = CURATED_SCHEMES
                    .iter()
                    .map(|s| s.id)
                    .collect::<Vec<_>>()
                    .join(", ");
                Err(format!(
                    "Esquema desconocido '{raw}'. Válidos: dynamic, custom, {valid}"
                ))
            }
        }
    }
}

pub fn build_default_plan(
    preflight: &InstallPreflight,
    cli: &InstallCliArgs,
) -> Result<InstallPlan, String> {
    let selected_modules = match &cli.modules {
        Some(req) => {
            let mut valid = Vec::new();
            let mut seen = BTreeSet::new();
            for m in req {
                if !preflight.manifest.modules.contains_key(m) {
                    let avail: Vec<&str> = preflight
                        .manifest
                        .modules
                        .keys()
                        .map(String::as_str)
                        .collect();
                    return Err(format!(
                        "Módulo desconocido '{m}'. Disponibles: {}",
                        avail.join(", ")
                    ));
                }
                if seen.insert(m.clone()) {
                    valid.push(m.clone());
                }
            }
            valid
        }
        None => preflight
            .manifest
            .modules
            .iter()
            .filter(|(_, spec)| !spec.optional)
            .map(|(name, _)| name.clone())
            .collect(),
    };

    let theme_polarity = match &cli.theme {
        Some(t) => match t.trim().to_ascii_lowercase().as_str() {
            "dark" | "oscuro" => "dark".to_string(),
            "light" | "claro" => "light".to_string(),
            other => {
                return Err(format!(
                    "Polaridad inválida '{other}'. Usa 'dark' o 'light'."
                ));
            }
        },
        None => {
            if preflight.current_cfg.theme == "light" {
                "light".to_string()
            } else {
                "dark".to_string()
            }
        }
    };

    let color_mode = match &cli.scheme {
        Some(s) => normalize_scheme_choice(s)?,
        None => {
            if preflight.current_cfg.dynamic_colors {
                "dynamic".to_string()
            } else if preflight.current_cfg.color_scheme.trim().is_empty() {
                "custom".to_string()
            } else {
                preflight.current_cfg.color_scheme.clone()
            }
        }
    };

    let selected_plugins = match &cli.plugins {
        Some(list) => {
            let mut out = Vec::new();
            let mut seen = BTreeSet::new();
            for p in list {
                let low = p.trim().to_ascii_lowercase();
                if plugins::find_catalog_plugin(&low).is_none() {
                    let valid = PLUGIN_CATALOG
                        .iter()
                        .map(|c| c.id)
                        .collect::<Vec<_>>()
                        .join(", ");
                    return Err(format!(
                        "Plugin desconocido '{p}'. Catálogo disponible: {valid}"
                    ));
                }
                if seen.insert(low.clone()) {
                    out.push(low);
                }
            }
            out
        }
        None => Vec::new(),
    };

    let selected_hooks = match &cli.hooks {
        Some(list) => {
            let mut out = Vec::new();
            let mut seen = BTreeSet::new();
            for h in list {
                let low = h.trim().to_ascii_lowercase();
                if low == "all" || low == "todos" {
                    for ev in HookEvent::ALL {
                        let s = ev.as_str().to_string();
                        if seen.insert(s.clone()) {
                            out.push(s);
                        }
                    }
                    continue;
                }
                let Some(ev) = HookEvent::parse(&low) else {
                    return Err(format!(
                        "Evento de hook desconocido '{h}'. Usa theme-set, wallpaper-set, post-update o all."
                    ));
                };
                let s = ev.as_str().to_string();
                if seen.insert(s.clone()) {
                    out.push(s);
                }
            }
            out
        }
        None => Vec::new(),
    };

    let pkg_audit = system::audit_manifest_packages(
        &preflight.manifest,
        &preflight.sys.family,
        Some(&selected_modules),
    );
    let has_missing_pkgs = !pkg_audit.missing_native.is_empty() || !pkg_audit.missing_aur.is_empty();

    let install_packages = if preflight.readonly_repo
        || matches!(preflight.sys.family, DistroFamily::NixOS)
        || cli.skip_pkgs
    {
        false
    } else if cli.install_pkgs {
        has_missing_pkgs
    } else if cli.non_interactive {
        // En --non-interactive nunca invocar pacman/dnf con sudo salvo --install-pkgs explícito
        false
    } else {
        has_missing_pkgs
    };

    let apply_links = !preflight.readonly_repo && !cli.skip_link;
    let create_btrfs_snapshot = !cli.no_snapshot
        && preflight.snapshot.topology.btrfs_root
        && preflight.snapshot.snapper_available
        && preflight.snapshot.writable_without_sudo;
    let include_cli_suite = selected_modules.iter().any(|m| m == "cli_suite");
    let detected_apps = detect_common_apps(&preflight.sys.family, include_cli_suite);
    let apply_detected_apps = cli.detect_apps.unwrap_or(!preflight.user_conf_existed);

    Ok(InstallPlan {
        selected_modules,
        install_packages,
        apply_links,
        refresh_config: !cli.skip_refresh,
        apply_detected_apps,
        detected_apps,
        create_backup: !cli.no_backup,
        create_btrfs_snapshot,
        theme_polarity,
        color_mode,
        selected_plugins,
        enable_plugins: cli.enable_plugins,
        selected_hooks,
        sync_satellites: true,
        reload_shell: !cli.no_reload,
        refresh_completions: !cli.no_completions,
        install_sddm_greeter: cli.with_greeter,
        force: cli.force,
    })
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct InstallStepOutcome {
    pub step: &'static str,
    pub status: &'static str, // "ok" | "planned" | "skipped" | "failed"
    pub detail: String,
}

impl InstallStepOutcome {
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
pub struct InstallReport {
    pub ok: bool,
    pub dry_run: bool,
    pub non_interactive: bool,
    pub cancelled: bool,
    pub preflight: InstallPreflight,
    pub plan: InstallPlan,
    pub pre_snapshot_id: Option<u64>,
    pub post_snapshot_id: Option<u64>,
    pub backup_id: Option<String>,
    pub steps: Vec<InstallStepOutcome>,
}

impl InstallReport {
    pub fn to_json(&self) -> String {
        let pre_json = self
            .pre_snapshot_id
            .map(|v| v.to_string())
            .unwrap_or_else(|| "null".to_string());
        let post_json = self
            .post_snapshot_id
            .map(|v| v.to_string())
            .unwrap_or_else(|| "null".to_string());
        let bak_json = self
            .backup_id
            .as_ref()
            .map(|s| format!("\"{}\"", json_escape(s)))
            .unwrap_or_else(|| "null".to_string());
        let steps_json = self
            .steps
            .iter()
            .map(InstallStepOutcome::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"ok\":{},\"dry_run\":{},\"non_interactive\":{},\"cancelled\":{},\"pre_snapshot_id\":{},\"post_snapshot_id\":{},\"backup_id\":{},\"preflight\":{},\"plan\":{},\"steps\":[{}]}}",
            self.ok,
            self.dry_run,
            self.non_interactive,
            self.cancelled,
            pre_json,
            post_json,
            bak_json,
            self.preflight.to_json(),
            self.plan.to_json(),
            steps_json,
        )
    }
}

fn json_str_array(items: &[String]) -> String {
    let joined = items
        .iter()
        .map(|s| format!("\"{}\"", json_escape(s)))
        .collect::<Vec<_>>()
        .join(",");
    format!("[{joined}]")
}

// =============================================================================
// Motor TUI ANSI / termios (0 crates externos · UTF-8 seguro · 6 pasos)
// =============================================================================

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum KeyEvent {
    Up,
    Down,
    Left,
    Right,
    Space,
    Enter,
    Tab,
    BackTab,
    Esc,
    Quit,
    DryRun,
    SelectAll,
    SelectNone,
    Interrupt,
    Other,
}

pub fn decode_key_bytes(bytes: &[u8]) -> KeyEvent {
    if bytes.is_empty() {
        return KeyEvent::Other;
    }
    if bytes == [0x03] {
        return KeyEvent::Interrupt;
    }
    if bytes == [0x1b] {
        return KeyEvent::Esc;
    }
    if bytes.starts_with(b"\x1b[A") || bytes.starts_with(b"\x1bOA") {
        return KeyEvent::Up;
    }
    if bytes.starts_with(b"\x1b[B") || bytes.starts_with(b"\x1bOB") {
        return KeyEvent::Down;
    }
    if bytes.starts_with(b"\x1b[C") || bytes.starts_with(b"\x1bOC") {
        return KeyEvent::Right;
    }
    if bytes.starts_with(b"\x1b[D") || bytes.starts_with(b"\x1bOD") {
        return KeyEvent::Left;
    }
    if bytes.starts_with(b"\x1b[Z") {
        return KeyEvent::BackTab;
    }
    match bytes[0] {
        b' ' => KeyEvent::Space,
        b'\r' | b'\n' => KeyEvent::Enter,
        b'\t' => KeyEvent::Tab,
        b'k' | b'K' => KeyEvent::Up,
        b'j' | b'J' => KeyEvent::Down,
        b'h' | b'H' | 0x7f | 0x08 => KeyEvent::Left,
        b'l' | b'L' => KeyEvent::Right,
        b'q' | b'Q' => KeyEvent::Quit,
        b'd' | b'D' => KeyEvent::DryRun,
        b'a' | b'A' => KeyEvent::SelectAll,
        b'n' | b'N' => KeyEvent::SelectNone,
        _ => KeyEvent::Other,
    }
}

pub fn truncate_chars(s: &str, max_chars: usize) -> String {
    if max_chars == 0 {
        return String::new();
    }
    let count = s.chars().count();
    if count <= max_chars {
        return s.to_string();
    }
    if max_chars == 1 {
        return "…".to_string();
    }
    let mut out: String = s.chars().take(max_chars - 1).collect();
    out.push('…');
    out
}

fn pad_chars(s: &str, width: usize) -> String {
    let truncated = truncate_chars(s, width);
    let len = truncated.chars().count();
    if len >= width {
        truncated
    } else {
        format!("{truncated}{}", " ".repeat(width - len))
    }
}

struct TuiSession {
    tty_in: fs::File,
    tty_out: fs::File,
    saved_stty: String,
    use_color: bool,
}

impl TuiSession {
    fn open() -> Result<Self, String> {
        let tty_in = OpenOptions::new()
            .read(true)
            .open("/dev/tty")
            .map_err(|e| format!("No se pudo abrir /dev/tty para lectura: {e}"))?;
        let mut tty_out = OpenOptions::new()
            .write(true)
            .open("/dev/tty")
            .map_err(|e| format!("No se pudo abrir /dev/tty para escritura: {e}"))?;

        let stty_in = tty_in
            .try_clone()
            .map_err(|e| format!("Error clonando fd de /dev/tty: {e}"))?;
        let saved_out = Command::new("stty")
            .arg("-g")
            .stdin(Stdio::from(stty_in))
            .output()
            .map_err(|e| format!("No se pudo consultar configuración stty: {e}"))?;
        if !saved_out.status.success() {
            return Err("stty -g falló sobre /dev/tty".to_string());
        }
        let saved_stty = String::from_utf8_lossy(&saved_out.stdout).trim().to_string();
        if saved_stty.is_empty() {
            return Err("stty -g devolvió estado vacío".to_string());
        }

        let raw_in = tty_in
            .try_clone()
            .map_err(|e| format!("Error clonando fd de /dev/tty: {e}"))?;
        let raw_status = Command::new("stty")
            .args(["-icanon", "-echo", "min", "1", "time", "0"])
            .stdin(Stdio::from(raw_in))
            .status()
            .map_err(|e| format!("Error activando modo cbreak stty: {e}"))?;
        if !raw_status.success() {
            return Err("stty -icanon -echo falló".to_string());
        }

        let _ = tty_out.write_all(b"\x1b[?1049h\x1b[?25l");
        let _ = tty_out.flush();

        let use_color = env::var_os("NO_COLOR").is_none()
            && env::var("TERM").map(|t| t != "dumb").unwrap_or(true);

        Ok(Self {
            tty_in,
            tty_out,
            saved_stty,
            use_color,
        })
    }

    fn size(&self) -> (usize, usize) {
        if let Ok(fd) = self.tty_in.try_clone()
            && let Ok(out) = Command::new("stty").arg("size").stdin(Stdio::from(fd)).output()
            && out.status.success()
        {
            let txt = String::from_utf8_lossy(&out.stdout);
            let mut parts = txt.split_whitespace();
            if let (Some(r), Some(c)) = (parts.next(), parts.next())
                && let (Ok(rows), Ok(cols)) = (r.parse::<usize>(), c.parse::<usize>())
            {
                return (rows.max(18), cols.max(58));
            }
        }
        (24, 88)
    }

    fn draw(&mut self, frame: &str) {
        let _ = self.tty_out.write_all(b"\x1b[H\x1b[2J");
        let _ = self.tty_out.write_all(frame.as_bytes());
        let _ = self.tty_out.flush();
    }

    fn read_key(&mut self) -> Option<KeyEvent> {
        let mut buf = [0u8; 16];
        match self.tty_in.read(&mut buf) {
            Ok(0) => None,
            Ok(n) => Some(decode_key_bytes(&buf[..n])),
            Err(_) => None,
        }
    }
}

impl Drop for TuiSession {
    fn drop(&mut self) {
        let _ = self.tty_out.write_all(b"\x1b[0m\x1b[?25h\x1b[?1049l");
        let _ = self.tty_out.flush();
        if let Ok(fd) = self.tty_in.try_clone() {
            let _ = Command::new("stty")
                .arg(&self.saved_stty)
                .stdin(Stdio::from(fd))
                .status();
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TuiExitAction {
    Apply,
    DryRun,
    Cancel,
}

#[derive(Debug, Clone)]
pub struct TuiApp {
    pub step: usize, // 0..6
    pub cursor: usize,
    pub plan: InstallPlan,
    pub module_names: Vec<String>,
}

const STEP_TITLES: &[&str] = &[
    "1/6 Diagnóstico",
    "2/6 Módulos",
    "3/6 Estética",
    "4/6 Extensiones",
    "5/6 Seguridad",
    "6/6 Confirmación",
];

impl TuiApp {
    pub fn new(preflight: &InstallPreflight, plan: InstallPlan) -> Self {
        let module_names = preflight.manifest.modules.keys().cloned().collect();
        Self {
            step: 0,
            cursor: 0,
            plan,
            module_names,
        }
    }

    fn item_count_for_step(&self, preflight: &InstallPreflight) -> usize {
        match self.step {
            0 => 0,
            // Módulos + toggles install_packages, apply_links, refresh_config
            1 => self.module_names.len() + 3,
            // Polaridad + dynamic + custom + 11 esquemas curados
            2 => 1 + 2 + CURATED_SCHEMES.len(),
            // 4 plugins + enable_plugins + 3 hooks
            3 => PLUGIN_CATALOG.len() + 1 + HookEvent::ALL.len(),
            // backup, snapshot, sync_satellites, reload_shell, refresh_completions, greeter, detect_apps
            4 => 7,
            // Resumen: Ejecutar, Dry-run, Cancelar
            5 => 3,
            _ => {
                let _ = preflight;
                0
            }
        }
    }

    pub fn handle_key(
        &mut self,
        key: KeyEvent,
        preflight: &InstallPreflight,
    ) -> Option<TuiExitAction> {
        match key {
            KeyEvent::Quit | KeyEvent::Esc | KeyEvent::Interrupt => {
                return Some(TuiExitAction::Cancel);
            }
            KeyEvent::DryRun => {
                return Some(TuiExitAction::DryRun);
            }
            KeyEvent::Left | KeyEvent::BackTab => {
                if self.step > 0 {
                    self.step -= 1;
                    self.cursor = 0;
                }
            }
            KeyEvent::Right | KeyEvent::Tab => {
                if self.step + 1 < STEP_TITLES.len() {
                    self.step += 1;
                    self.cursor = 0;
                }
            }
            KeyEvent::Up => {
                let max = self.item_count_for_step(preflight);
                if max > 0 {
                    self.cursor = if self.cursor == 0 {
                        max - 1
                    } else {
                        self.cursor - 1
                    };
                }
            }
            KeyEvent::Down => {
                let max = self.item_count_for_step(preflight);
                if max > 0 {
                    self.cursor = (self.cursor + 1) % max;
                }
            }
            KeyEvent::SelectAll => match self.step {
                1 => self.plan.selected_modules = self.module_names.clone(),
                3 => {
                    self.plan.selected_plugins =
                        PLUGIN_CATALOG.iter().map(|c| c.id.to_string()).collect();
                    self.plan.enable_plugins = true;
                    self.plan.selected_hooks = HookEvent::ALL
                        .iter()
                        .map(|h| h.as_str().to_string())
                        .collect();
                }
                _ => {}
            },
            KeyEvent::SelectNone => match self.step {
                1 => self.plan.selected_modules.clear(),
                3 => {
                    self.plan.selected_plugins.clear();
                    self.plan.selected_hooks.clear();
                }
                _ => {}
            },
            KeyEvent::Space => self.toggle_current_item(preflight),
            KeyEvent::Enter => {
                if self.step == 5 {
                    return match self.cursor {
                        0 => Some(TuiExitAction::Apply),
                        1 => Some(TuiExitAction::DryRun),
                        _ => Some(TuiExitAction::Cancel),
                    };
                }
                if self.step == 2 || self.step == 3 || self.step == 4 || self.step == 1 {
                    // Enter avanza al siguiente paso cómodamente tras revisar o alternar con Espacio
                    self.step += 1;
                    self.cursor = 0;
                } else if self.step + 1 < STEP_TITLES.len() {
                    self.step += 1;
                    self.cursor = 0;
                }
            }
            KeyEvent::Other => {}
        }
        None
    }

    fn toggle_current_item(&mut self, preflight: &InstallPreflight) {
        match self.step {
            1 => {
                let m_len = self.module_names.len();
                if self.cursor < m_len {
                    let mod_name = &self.module_names[self.cursor];
                    if let Some(pos) = self.plan.selected_modules.iter().position(|x| x == mod_name)
                    {
                        self.plan.selected_modules.remove(pos);
                    } else {
                        self.plan.selected_modules.push(mod_name.clone());
                    }
                } else {
                    match self.cursor - m_len {
                        0 => {
                            if !preflight.readonly_repo
                                && !matches!(preflight.sys.family, DistroFamily::NixOS)
                            {
                                self.plan.install_packages = !self.plan.install_packages;
                            }
                        }
                        1 => {
                            if !preflight.readonly_repo {
                                self.plan.apply_links = !self.plan.apply_links;
                            }
                        }
                        2 => self.plan.refresh_config = !self.plan.refresh_config,
                        _ => {}
                    }
                }
            }
            2 => {
                if self.cursor == 0 {
                    self.plan.theme_polarity = if self.plan.theme_polarity == "dark" {
                        "light".to_string()
                    } else {
                        "dark".to_string()
                    };
                } else if self.cursor == 1 {
                    self.plan.color_mode = "dynamic".to_string();
                } else if self.cursor == 2 {
                    self.plan.color_mode = "custom".to_string();
                } else if let Some(spec) = CURATED_SCHEMES.get(self.cursor - 3) {
                    self.plan.color_mode = spec.id.to_string();
                }
            }
            3 => {
                let p_len = PLUGIN_CATALOG.len();
                if self.cursor < p_len {
                    let pid = PLUGIN_CATALOG[self.cursor].id;
                    if let Some(pos) = self.plan.selected_plugins.iter().position(|x| x == pid) {
                        self.plan.selected_plugins.remove(pos);
                    } else {
                        self.plan.selected_plugins.push(pid.to_string());
                        self.plan.enable_plugins = true;
                    }
                } else if self.cursor == p_len {
                    self.plan.enable_plugins = !self.plan.enable_plugins;
                } else if let Some(ev) = HookEvent::ALL.get(self.cursor - p_len - 1) {
                    let ev_str = ev.as_str();
                    if let Some(pos) = self.plan.selected_hooks.iter().position(|x| x == ev_str) {
                        self.plan.selected_hooks.remove(pos);
                    } else {
                        self.plan.selected_hooks.push(ev_str.to_string());
                    }
                }
            }
            4 => match self.cursor {
                0 => self.plan.create_backup = !self.plan.create_backup,
                1 => {
                    if preflight.snapshot.topology.btrfs_root
                        && preflight.snapshot.snapper_available
                        && preflight.snapshot.writable_without_sudo
                    {
                        self.plan.create_btrfs_snapshot = !self.plan.create_btrfs_snapshot;
                    }
                }
                2 => self.plan.sync_satellites = !self.plan.sync_satellites,
                3 => self.plan.reload_shell = !self.plan.reload_shell,
                4 => self.plan.refresh_completions = !self.plan.refresh_completions,
                5 => self.plan.install_sddm_greeter = !self.plan.install_sddm_greeter,
                6 => self.plan.apply_detected_apps = !self.plan.apply_detected_apps,
                _ => {}
            },
            5 => {
                // En confirmación Espacio actúa igual que seleccionar acción
            }
            _ => {}
        }
    }

    fn active_accent_rgb(&self, preflight: &InstallPreflight) -> (u8, u8, u8) {
        let hex = if let Some(spec) = wallpaper::find_curated_scheme(&self.plan.color_mode) {
            spec.accent
        } else {
            preflight.current_cfg.accent.as_str()
        };
        parse_hex_rgb(hex).unwrap_or((245, 46, 62))
    }

    pub fn render(&self, preflight: &InstallPreflight, rows: usize, cols: usize, use_color: bool) -> String {
        let width = cols.clamp(58, 120);
        let inner_w = width.saturating_sub(4);
        let (ar, ag, ab) = self.active_accent_rgb(preflight);

        let c_accent = if use_color {
            format!("\x1b[1;38;2;{ar};{ag};{ab}m")
        } else {
            String::new()
        };
        let c_dim = if use_color { "\x1b[2m" } else { "" };
        let c_bold = if use_color { "\x1b[1m" } else { "" };
        let c_ok = if use_color { "\x1b[32m" } else { "" };
        let c_warn = if use_color { "\x1b[33m" } else { "" };
        let c_reset = if use_color { "\x1b[0m" } else { "" };

        let mut lines: Vec<String> = Vec::new();
        let border = "─".repeat(width.saturating_sub(2));
        lines.push(format!("{c_accent}╭{border}╮{c_reset}"));

        let step_badge = format!("[{}]", STEP_TITLES[self.step]);
        let badge_len = step_badge.chars().count();
        let left_budget = inner_w.saturating_sub(badge_len + 2);
        let full_prefix = "NIMBO · Instalador Interactivo";
        let compact_prefix = "NIMBO · Instalador";
        let full_prefix_len = full_prefix.chars().count();
        let compact_prefix_len = compact_prefix.chars().count();
        let left = if left_budget >= full_prefix_len + 3 + 6 {
            let distro = truncate_chars(&preflight.sys.pretty_name, left_budget - full_prefix_len - 3);
            format!("{full_prefix} ({distro})")
        } else if left_budget >= compact_prefix_len + 3 + 3 {
            let distro = truncate_chars(&preflight.sys.pretty_name, left_budget - compact_prefix_len - 3);
            format!("{compact_prefix} ({distro})")
        } else {
            truncate_chars(compact_prefix, left_budget)
        };
        let pad_mid = inner_w.saturating_sub(left.chars().count() + badge_len).max(2);
        let header = format!("{left}{}{step_badge}", " ".repeat(pad_mid));
        lines.push(format!(
            "{c_accent}│{c_reset} {c_bold}{}{c_reset} {c_accent}│{c_reset}",
            pad_chars(&header, inner_w)
        ));

        let step_bar: String = STEP_TITLES
            .iter()
            .enumerate()
            .map(|(idx, title)| {
                let short = title.split_whitespace().nth(1).unwrap_or(title);
                if idx == self.step {
                    format!("{c_accent}[{short}]{c_reset}")
                } else {
                    format!("{c_dim}{short}{c_reset}")
                }
            })
            .collect::<Vec<_>>()
            .join(" · ");
        lines.push(format!(
            "{c_accent}│{c_reset} {} {c_accent}│{c_reset}",
            pad_chars_with_ansi(&step_bar, inner_w)
        ));
        lines.push(format!("{c_accent}├{border}┤{c_reset}"));

        let body_lines = self.render_body(preflight, inner_w, use_color, ar, ag, ab);
        let max_body = rows.saturating_sub(8).max(8);
        for line in body_lines.iter().take(max_body) {
            lines.push(format!(
                "{c_accent}│{c_reset} {} {c_accent}│{c_reset}",
                pad_chars_with_ansi(line, inner_w)
            ));
        }
        for _ in body_lines.len()..max_body {
            lines.push(format!(
                "{c_accent}│{c_reset} {} {c_accent}│{c_reset}",
                " ".repeat(inner_w)
            ));
        }

        lines.push(format!("{c_accent}├{border}┤{c_reset}"));
        let footer = match self.step {
            0 => "→ / Enter: Continuar   d: Simular --dry-run   q/Esc: Salir",
            1 | 3 => "↑↓ Mover   Espacio: Alternar   a: Todos   n: Ninguno   ←→ Paso   Enter: Sig.",
            2 | 4 => "↑↓ Mover   Espacio: Seleccionar/Alternar   ←→ Paso   d: Dry-run   q: Salir",
            _ => "↑↓ Elegir   Enter: Confirmar acción   d: Simular --dry-run   ←: Volver   q: Cancelar",
        };
        let status_dot = if preflight.readonly_repo {
            format!("{c_warn}EROFS/NixOS{c_reset}")
        } else {
            format!("{c_ok}Listo{c_reset}")
        };
        let footer_line = format!("{c_dim}{}{c_reset}  [{status_dot}]", truncate_chars(footer, inner_w.saturating_sub(15)));
        lines.push(format!(
            "{c_accent}│{c_reset} {} {c_accent}│{c_reset}",
            pad_chars_with_ansi(&footer_line, inner_w)
        ));
        lines.push(format!("{c_accent}╰{border}╯{c_reset}"));

        lines.join("\n")
    }

    fn render_body(
        &self,
        preflight: &InstallPreflight,
        inner_w: usize,
        use_color: bool,
        ar: u8,
        ag: u8,
        ab: u8,
    ) -> Vec<String> {
        let c_accent = if use_color {
            format!("\x1b[1;38;2;{ar};{ag};{ab}m")
        } else {
            String::new()
        };
        let c_dim = if use_color { "\x1b[2m" } else { "" };
        let c_ok = if use_color { "\x1b[32m" } else { "" };
        let c_warn = if use_color { "\x1b[33m" } else { "" };
        let c_reset = if use_color { "\x1b[0m" } else { "" };

        let row_line = |selected: bool, checked: bool, label: &str, detail: &str| -> String {
            let ptr = if selected { format!("{c_accent}>{c_reset}") } else { " ".to_string() };
            let box_mark = if checked {
                format!("{c_ok}[x]{c_reset}")
            } else {
                format!("{c_dim}[ ]{c_reset}")
            };
            let combined = if detail.is_empty() {
                label.to_string()
            } else {
                format!("{label}  {c_dim}{detail}{c_reset}")
            };
            format!("{ptr} {box_mark} {}", truncate_chars_preserve_plain(&combined, inner_w.saturating_sub(7)))
        };

        let mut out = Vec::new();
        match self.step {
            0 => {
                out.push(format!("{c_accent}Diagnóstico Pre-Vuelo (0 modificaciones realizadas):{c_reset}"));
                out.push(String::new());
                out.push(format!(
                    "  Sistema   : {} ({}) · Kernel {}",
                    preflight.sys.pretty_name,
                    preflight.sys.family.as_str(),
                    preflight.sys.kernel
                ));
                out.push(format!(
                    "  Memoria   : {} MiB totales ({} MiB libres)",
                    preflight.sys.mem_total_mib, preflight.sys.mem_avail_mib
                ));
                let gpu_summary = if preflight.gpu.devices.is_empty() {
                    "No detectado".to_string()
                } else {
                    preflight
                        .gpu
                        .devices
                        .iter()
                        .map(|d| format!("{} ({}, {})", d.model, d.role, d.runtime_status))
                        .collect::<Vec<_>>()
                        .join(" + ")
                };
                out.push(format!("  Topología : {}", truncate_chars(&gpu_summary, inner_w.saturating_sub(14))));
                out.push(format!(
                    "  Btrfs     : raiz_btrfs={} · layout={} · snapper_sin_sudo={}",
                    preflight.snapshot.topology.btrfs_root,
                    preflight.snapshot.topology.layout,
                    preflight.snapshot.writable_without_sudo
                ));
                out.push(format!(
                    "  Paquetes  : {}/{} instalados (faltan nativos={}, AUR={})",
                    preflight.packages.total_installed,
                    preflight.packages.total_required,
                    preflight.packages.missing_native.len(),
                    preflight.packages.missing_aur.len()
                ));
                out.push(format!(
                    "  Dotfiles  : {}/{} enlazados ({} pendientes) · EROFS={}",
                    preflight.already_linked,
                    preflight.total_links,
                    preflight.pending_links,
                    preflight.readonly_repo
                ));
                out.push(format!(
                    "  Wayland   : Hyprland={} · Quickshell={} · Greeter SDDM activo={} · git={} · cargo={}",
                    preflight.hyprland_present,
                    preflight.quickshell_present,
                    preflight.greeter.nimbo_active,
                    preflight.git_present,
                    preflight.cargo_present
                ));
                out.push(format!(
                    "  Extensión : {} plugins instalados · {} hooks listos",
                    preflight.installed_plugins.plugins.len(),
                    preflight.existing_ready_hooks
                ));
                out.push(format!(
                    "  Apps      : {}",
                    truncate_chars(&preflight.detected_apps.summary(), inner_w.saturating_sub(14))
                ));
            }
            1 => {
                out.push(format!("{c_accent}Selección de módulos (manifests/packages.toml) y despliegue:{c_reset}"));
                let audit_map: std::collections::BTreeMap<&str, &system::ModulePackageAudit> =
                    preflight
                        .packages
                        .modules
                        .iter()
                        .map(|m| (m.name.as_str(), m))
                        .collect();
                for (idx, mname) in self.module_names.iter().enumerate() {
                    let checked = self.plan.selected_modules.iter().any(|x| x == mname);
                    let detail = if let Some(aud) = audit_map.get(mname.as_str()) {
                        let miss = aud.missing_native.len() + aud.missing_aur.len();
                        let opt = if aud.optional { " [opc]" } else { "" };
                        if miss == 0 {
                            format!("{}/{}{} OK", aud.installed.len(), aud.native.len() + aud.aur.len(), opt)
                        } else {
                            format!("faltan {miss}{} — {}", opt, aud.description)
                        }
                    } else {
                        String::new()
                    };
                    out.push(row_line(self.cursor == idx, checked, mname, &detail));
                }
                out.push(String::new());
                let base = self.module_names.len();
                let pkg_note = if preflight.readonly_repo || matches!(preflight.sys.family, DistroFamily::NixOS) {
                    "(deshabilitado en NixOS/solo lectura)"
                } else {
                    "(ejecuta pacman/AUR/dnf solo para faltantes)"
                };
                out.push(row_line(
                    self.cursor == base,
                    self.plan.install_packages,
                    "Sincronizar paquetes faltantes del sistema",
                    pkg_note,
                ));
                out.push(row_line(
                    self.cursor == base + 1,
                    self.plan.apply_links,
                    "Aplicar symlinks transaccionales (nimbo link)",
                    &format!("{} pendientes", preflight.pending_links),
                ));
                out.push(row_line(
                    self.cursor == base + 2,
                    self.plan.refresh_config,
                    "Sincronizar nimbo.conf + hypr-user.lua (refresh-config)",
                    "preserva ajustes del usuario",
                ));
            }
            2 => {
                out.push(format!("{c_accent}Polaridad y esquema cromático («Marea Viva»):{c_reset}"));
                let pol_label = format!("Polaridad de interfaz: {}", self.plan.theme_polarity.to_uppercase());
                out.push(row_line(
                    self.cursor == 0,
                    self.plan.theme_polarity == "dark",
                    &pol_label,
                    "Espacio para alternar dark/light",
                ));
                out.push(row_line(
                    self.cursor == 1,
                    self.plan.color_mode == "dynamic",
                    "dynamic — Extrae paleta perceptual desde tu fondo activo",
                    "",
                ));
                out.push(row_line(
                    self.cursor == 2,
                    self.plan.color_mode == "custom",
                    "custom — Mantiene acento manual actual",
                    &preflight.current_cfg.accent,
                ));
                for (idx, spec) in CURATED_SCHEMES.iter().enumerate() {
                    let row_idx = idx + 3;
                    let swatch = if use_color {
                        if let Some((sr, sg, sb)) = parse_hex_rgb(spec.accent) {
                            format!("\x1b[38;2;{sr};{sg};{sb}m██{c_reset} ")
                        } else {
                            String::new()
                        }
                    } else {
                        String::new()
                    };
                    let lbl = format!("{swatch}{:<12} ({})", spec.id, spec.label);
                    out.push(row_line(
                        self.cursor == row_idx,
                        self.plan.color_mode == spec.id,
                        &lbl,
                        spec.subtitle,
                    ));
                }
            }
            3 => {
                out.push(format!("{c_accent}Plugins nativos 100% NimboTheme y Hooks de usuario:{c_reset}"));
                for (idx, spec) in PLUGIN_CATALOG.iter().enumerate() {
                    let checked = self.plan.selected_plugins.iter().any(|p| p == spec.id);
                    let existing = preflight
                        .installed_plugins
                        .plugins
                        .iter()
                        .find(|p| p.id == spec.id);
                    let extra = match existing {
                        Some(p) if p.contract_ok => format!("[instalado OK] {}", spec.description),
                        Some(_) => format!("{c_warn}[instalado legado]{c_reset} {}", spec.description),
                        None => format!("[{}] {}", spec.plugin_type, spec.description),
                    };
                    out.push(row_line(self.cursor == idx, checked, spec.id, &extra));
                }
                let p_len = PLUGIN_CATALOG.len();
                out.push(row_line(
                    self.cursor == p_len,
                    self.plan.enable_plugins,
                    "Habilitar automáticamente los plugins seleccionados",
                    "widgets.enabled_plugins",
                ));
                out.push(String::new());
                out.push(format!("{c_dim}Plantillas de hooks en ~/.config/nimbo/hooks/:{c_reset}"));
                for (h_idx, ev) in HookEvent::ALL.iter().enumerate() {
                    let row_idx = p_len + 1 + h_idx;
                    let checked = self.plan.selected_hooks.iter().any(|h| h == ev.as_str());
                    out.push(row_line(
                        self.cursor == row_idx,
                        checked,
                        ev.as_str(),
                        ev.description(),
                    ));
                }
            }
            4 => {
                out.push(format!("{c_accent}Seguridad, sincronización y componentes del sistema:{c_reset}"));
                out.push(row_line(
                    self.cursor == 0,
                    self.plan.create_backup,
                    "Crear respaldo XDG previo en ~/.local/state/nimbo/backups",
                    "recomendado",
                ));
                let snap_detail = if !preflight.snapshot.topology.btrfs_root {
                    "raíz no es Btrfs"
                } else if !preflight.snapshot.snapper_available {
                    "snapper no detectado"
                } else if !preflight.snapshot.writable_without_sudo {
                    "sin permiso ALLOW_USERS"
                } else {
                    "par pre/post en snapper (sin sudo)"
                };
                out.push(row_line(
                    self.cursor == 1,
                    self.plan.create_btrfs_snapshot,
                    "Snapshot Btrfs pre/post-install",
                    snap_detail,
                ));
                out.push(row_line(
                    self.cursor == 2,
                    self.plan.sync_satellites,
                    "Sincronizar Kitty, Neovim, GTK, Qt6ct y caché SDDM",
                    "sync-apps + caps --refresh",
                ));
                out.push(row_line(
                    self.cursor == 3,
                    self.plan.reload_shell,
                    "Notificar recarga segura IPC a Quickshell activo",
                    "sin matar procesos",
                ));
                out.push(row_line(
                    self.cursor == 4,
                    self.plan.refresh_completions,
                    "Regenerar caché de completado Zsh (~/.cache/nimbo)",
                    "400+ flags y claves",
                ));
                out.push(row_line(
                    self.cursor == 5,
                    self.plan.install_sddm_greeter,
                    "Instalar tema SDDM Qt6 «Marea Viva» en /usr/share/sddm",
                    "requiere pkexec/sudo",
                ));
                out.push(row_line(
                    self.cursor == 6,
                    self.plan.apply_detected_apps,
                    "Aplicar apps comunes detectadas para tu distro en nimbo.conf",
                    &self.plan.detected_apps.summary(),
                ));
            }
            _ => {
                out.push(format!("{c_accent}Resumen del plan de instalación:{c_reset}"));
                let audit = system::audit_manifest_packages(
                    &preflight.manifest,
                    &preflight.sys.family,
                    Some(&self.plan.selected_modules),
                );
                let miss_cnt = audit.missing_native.len() + audit.missing_aur.len();
                out.push(format!("  Módulos        : {}", self.plan.selected_modules.join(", ")));
                out.push(format!(
                    "  Paquetes       : {} (faltantes={miss_cnt})",
                    if self.plan.install_packages { "instalar faltantes" } else { "omitir" }
                ));
                out.push(format!(
                    "  Dotfiles/Config: link={} · refresh-config={} · backup={} · btrfs={}",
                    self.plan.apply_links,
                    self.plan.refresh_config,
                    self.plan.create_backup,
                    self.plan.create_btrfs_snapshot
                ));
                out.push(format!(
                    "  Apps comunes   : aplicar={} ({})",
                    self.plan.apply_detected_apps,
                    truncate_chars(&self.plan.detected_apps.summary(), inner_w.saturating_sub(32))
                ));
                out.push(format!(
                    "  Estética       : tema={} · esquema={}",
                    self.plan.theme_polarity, self.plan.color_mode
                ));
                out.push(format!(
                    "  Plugins/Hooks  : plugins=[{}] (enable={}) · hooks=[{}]",
                    self.plan.selected_plugins.join(","),
                    self.plan.enable_plugins,
                    self.plan.selected_hooks.join(",")
                ));
                out.push(format!(
                    "  Sistema        : sync_apps={} · reload={} · zsh={} · greeter_sddm={}",
                    self.plan.sync_satellites,
                    self.plan.reload_shell,
                    self.plan.refresh_completions,
                    self.plan.install_sddm_greeter
                ));
                out.push(String::new());
                out.push(row_line(self.cursor == 0, self.cursor == 0, "Aplicar plan de instalación ahora", "Enter"));
                out.push(row_line(self.cursor == 1, self.cursor == 1, "Simular (--dry-run) sin modificar el sistema", "d"));
                out.push(row_line(self.cursor == 2, self.cursor == 2, "Cancelar y salir", "q / Esc"));
            }
        }
        out
    }
}

fn parse_hex_rgb(hex: &str) -> Option<(u8, u8, u8)> {
    let clean = hex.trim().strip_prefix('#').unwrap_or(hex.trim());
    if clean.len() != 6 {
        return None;
    }
    let r = u8::from_str_radix(&clean[0..2], 16).ok()?;
    let g = u8::from_str_radix(&clean[2..4], 16).ok()?;
    let b = u8::from_str_radix(&clean[4..6], 16).ok()?;
    Some((r, g, b))
}

fn visible_char_len(s: &str) -> usize {
    let mut count = 0usize;
    let mut chars = s.chars();
    while let Some(c) = chars.next() {
        if c == '\x1b' && chars.as_str().starts_with('[') {
            chars.next();
            for nc in chars.by_ref() {
                if nc.is_ascii_alphabetic() {
                    break;
                }
            }
            continue;
        }
        count += 1;
    }
    count
}

fn pad_chars_with_ansi(s: &str, width: usize) -> String {
    let vis = visible_char_len(s);
    if vis >= width {
        return truncate_ansi_preserving(s, width);
    }
    format!("{s}{}", " ".repeat(width - vis))
}

fn truncate_chars_preserve_plain(s: &str, max_chars: usize) -> String {
    if visible_char_len(s) <= max_chars {
        return s.to_string();
    }
    truncate_ansi_preserving(s, max_chars)
}

fn truncate_ansi_preserving(s: &str, max_chars: usize) -> String {
    if max_chars == 0 {
        return String::new();
    }
    let mut out = String::new();
    let mut vis = 0usize;
    let mut saw_ansi = false;
    let mut chars = s.chars().peekable();
    let limit = max_chars.saturating_sub(1);

    while let Some(c) = chars.next() {
        if c == '\x1b' && chars.peek() == Some(&'[') {
            saw_ansi = true;
            out.push(c);
            if let Some(br) = chars.next() {
                out.push(br);
            }
            for nc in chars.by_ref() {
                out.push(nc);
                if nc.is_ascii_alphabetic() {
                    break;
                }
            }
            continue;
        }
        if vis >= limit {
            out.push('…');
            break;
        }
        out.push(c);
        vis += 1;
    }
    if saw_ansi {
        out.push_str("\x1b[0m");
    }
    out
}

fn run_interactive_tui(preflight: &InstallPreflight, initial_plan: InstallPlan) -> Result<(TuiExitAction, InstallPlan), String> {
    let mut session = TuiSession::open()?;
    let mut app = TuiApp::new(preflight, initial_plan);
    let use_color = session.use_color;

    let action = loop {
        let (rows, cols) = session.size();
        let frame = app.render(preflight, rows, cols, use_color);
        session.draw(&frame);
        let Some(key) = session.read_key() else {
            break TuiExitAction::Cancel;
        };
        if let Some(exit_action) = app.handle_key(key, preflight) {
            break exit_action;
        }
    };

    drop(session);
    Ok((action, app.plan))
}

// =============================================================================
// Ejecutor transaccional de instalación
// =============================================================================

pub fn execute_install_plan(
    preflight: &InstallPreflight,
    plan: &InstallPlan,
    dry_run: bool,
    non_interactive: bool,
    allow_pkg_install_exec: bool,
) -> InstallReport {
    let repo_root = &preflight.repo_root;
    let cfg_paths = ConfigPaths::for_repo(repo_root);
    let hypr_user_lua = theme::config_nimbo_dir().join("hypr-user.lua");
    let backups_dir = snapshot::default_backups_dir();

    let mut steps: Vec<InstallStepOutcome> = Vec::new();
    let mut pre_snapshot_id: Option<u64> = None;
    let mut post_snapshot_id: Option<u64> = None;
    let mut backup_id: Option<String> = None;
    let mut ok = true;

    // 1. Backup XDG local
    if !plan.create_backup {
        steps.push(InstallStepOutcome {
            step: "backup_local",
            status: "skipped",
            detail: "Omitido por configuración/--no-backup".to_string(),
        });
    } else if dry_run {
        steps.push(InstallStepOutcome {
            step: "backup_local",
            status: "planned",
            detail: format!(
                "Respaldo de nimbo.conf y hypr-user.lua en {}",
                backups_dir.display()
            ),
        });
    } else {
        let git_head = lifecycle::inspect_git_state(repo_root, None).head_short;
        match snapshot::create_local_config_backup(
            &backups_dir,
            &cfg_paths.user_conf,
            &hypr_user_lua,
            "pre-install",
            git_head.as_deref(),
        ) {
            Ok(info) => {
                backup_id = Some(info.id.clone());
                steps.push(InstallStepOutcome {
                    step: "backup_local",
                    status: "ok",
                    detail: format!("Backup local creado: {}", info.id),
                });
            }
            Err(e) => {
                ok = false;
                steps.push(InstallStepOutcome {
                    step: "backup_local",
                    status: "failed",
                    detail: e,
                });
            }
        }
    }

    // 2. Snapshot Btrfs pre-install (snapper sin sudo)
    if !ok {
        steps.push(InstallStepOutcome {
            step: "snapshot_pre",
            status: "skipped",
            detail: "Omitido por fallo previo".to_string(),
        });
    } else if !plan.create_btrfs_snapshot {
        steps.push(InstallStepOutcome {
            step: "snapshot_pre",
            status: "skipped",
            detail: "Omitido (sin Btrfs/snapper escribible o --no-snapshot)".to_string(),
        });
    } else {
        match snapshot::create_snapper_snapshot(
            &preflight.snapshot.selected_config,
            "pre",
            None,
            "number",
            "nimbo: pre-install",
            false,
            dry_run,
        ) {
            Ok(out) => {
                pre_snapshot_id = out.id;
                steps.push(InstallStepOutcome {
                    step: "snapshot_pre",
                    status: if dry_run { "planned" } else { "ok" },
                    detail: if dry_run {
                        out.command
                    } else {
                        format!(
                            "Snapshot pre #{} en '{}'",
                            out.id.unwrap_or(0),
                            out.config
                        )
                    },
                });
            }
            Err(e) => {
                ok = false;
                steps.push(InstallStepOutcome {
                    step: "snapshot_pre",
                    status: "failed",
                    detail: e,
                });
            }
        }
    }

    // 3. Sincronización de paquetes faltantes
    let pkg_audit = system::audit_manifest_packages(
        &preflight.manifest,
        &preflight.sys.family,
        Some(&plan.selected_modules),
    );
    if !ok {
        steps.push(InstallStepOutcome {
            step: "packages",
            status: "skipped",
            detail: "Omitido por fallo previo".to_string(),
        });
    } else if !plan.install_packages {
        let missing_total = pkg_audit.missing_native.len() + pkg_audit.missing_aur.len();
        steps.push(InstallStepOutcome {
            step: "packages",
            status: "skipped",
            detail: if missing_total == 0 {
                format!(
                    "Todos los paquetes seleccionados ({}) ya están instalados",
                    pkg_audit.total_installed
                )
            } else {
                format!(
                    "Omitido ({} faltantes: usa 'nimbo pkgs check' o --install-pkgs)",
                    missing_total
                )
            },
        });
    } else {
        let pkg_outcome = handle_packages_step(
            &preflight.sys,
            &pkg_audit,
            dry_run,
            non_interactive,
            allow_pkg_install_exec,
        );
        if pkg_outcome.status == "failed" {
            ok = false;
        }
        steps.push(pkg_outcome);
    }

    // 4. Enlazado transaccional de dotfiles
    if !ok {
        steps.push(InstallStepOutcome {
            step: "link",
            status: "skipped",
            detail: "Omitido por fallo previo".to_string(),
        });
    } else if !plan.apply_links {
        steps.push(InstallStepOutcome {
            step: "link",
            status: "skipped",
            detail: if preflight.readonly_repo {
                "Solo lectura/NixOS: enlaces gestionados por Home Manager".to_string()
            } else {
                "Omitido por --skip-link".to_string()
            },
        });
    } else {
        match linker::apply_links(repo_root, &preflight.manifest.links, dry_run) {
            Ok(outcomes) => {
                let changed = outcomes
                    .iter()
                    .filter(|o| !o.status.starts_with("OK"))
                    .count();
                steps.push(InstallStepOutcome {
                    step: "link",
                    status: if dry_run { "planned" } else { "ok" },
                    detail: format!(
                        "{} entradas [[links]] verificadas ({changed} {})",
                        outcomes.len(),
                        if dry_run { "pendientes" } else { "enlazadas" }
                    ),
                });
            }
            Err(e) => {
                ok = false;
                steps.push(InstallStepOutcome {
                    step: "link",
                    status: "failed",
                    detail: e,
                });
            }
        }
    }

    // 5. Refresh no destructivo de nimbo.conf y hypr-user.lua
    if !ok {
        steps.push(InstallStepOutcome {
            step: "refresh_config",
            status: "skipped",
            detail: "Omitido por fallo previo".to_string(),
        });
    } else if !plan.refresh_config {
        steps.push(InstallStepOutcome {
            step: "refresh_config",
            status: "skipped",
            detail: "Omitido por --skip-refresh".to_string(),
        });
    } else {
        match lifecycle::run_refresh_config_with_paths(
            repo_root,
            &cfg_paths,
            &hypr_user_lua,
            &backups_dir,
            RefreshConfigOpts {
                dry_run,
                create_backup: false,
                reload: false,
                sync_apps: false,
            },
        ) {
            Ok(rep) => {
                let mut detail = format!(
                    "nimbo.conf: +{} claves (preservadas={}), hypr-user.lua: {}",
                    rep.added_keys.len(),
                    rep.preserved_user_keys,
                    rep.hypr_action
                );
                let mut step_failed = false;
                if plan.apply_detected_apps {
                    if !dry_run {
                        let pairs = [
                            ("apps.files", plan.detected_apps.files.as_str()),
                            ("apps.terminal", plan.detected_apps.terminal.as_str()),
                            ("apps.browser", plan.detected_apps.browser.as_str()),
                            ("apps.code", plan.detected_apps.code.as_str()),
                            ("apps.music", plan.detected_apps.music.as_str()),
                            ("apps.chat", plan.detected_apps.chat.as_str()),
                        ];
                        for (k, v) in pairs {
                            if let Err(e) = theme::set_config_key_opts(repo_root, k, v, false) {
                                ok = false;
                                step_failed = true;
                                detail.push_str(&format!("; error aplicando {k}: {e}"));
                                break;
                            }
                        }
                    }
                    if !step_failed {
                        detail.push_str(&format!(
                            "; apps_detectadas: {}",
                            plan.detected_apps.summary()
                        ));
                    }
                }
                steps.push(InstallStepOutcome {
                    step: "refresh_config",
                    status: if step_failed {
                        "failed"
                    } else if dry_run {
                        "planned"
                    } else {
                        "ok"
                    },
                    detail,
                });
            }
            Err(e) => {
                ok = false;
                steps.push(InstallStepOutcome {
                    step: "refresh_config",
                    status: "failed",
                    detail: e,
                });
            }
        }
    }

    // 6. Polaridad y esquema cromático
    if !ok {
        steps.push(InstallStepOutcome {
            step: "appearance",
            status: "skipped",
            detail: "Omitido por fallo previo".to_string(),
        });
    } else if dry_run {
        steps.push(InstallStepOutcome {
            step: "appearance",
            status: "planned",
            detail: format!(
                "theme={}, color_mode={}",
                plan.theme_polarity, plan.color_mode
            ),
        });
    } else {
        let res = apply_appearance_plan(repo_root, plan);
        match res {
            Ok(msg) => steps.push(InstallStepOutcome {
                step: "appearance",
                status: "ok",
                detail: msg,
            }),
            Err(e) => {
                ok = false;
                steps.push(InstallStepOutcome {
                    step: "appearance",
                    status: "failed",
                    detail: e,
                });
            }
        }
    }

    // 7. Instalación de plugins del catálogo nativo
    if !ok || plan.selected_plugins.is_empty() {
        steps.push(InstallStepOutcome {
            step: "plugins",
            status: "skipped",
            detail: if !ok {
                "Omitido por fallo previo".to_string()
            } else {
                "Sin plugins seleccionados".to_string()
            },
        });
    } else {
        let plugins_dir = plugins::default_plugins_dir();
        let mut installed_names = Vec::new();
        let mut step_err = None;
        for pid in &plan.selected_plugins {
            let opts = InstallPluginOpts {
                id_override: None,
                force_bar: false,
                enable: plan.enable_plugins,
                force_overwrite: plan.force,
                dry_run,
                run_qmllint: false,
                no_reload: true,
            };
            match plugins::install_plugin_in(repo_root, &plugins_dir, pid, &opts) {
                Ok(_) => installed_names.push(pid.clone()),
                Err(e) => {
                    step_err = Some(e);
                    break;
                }
            }
        }
        if let Some(err) = step_err {
            ok = false;
            steps.push(InstallStepOutcome {
                step: "plugins",
                status: "failed",
                detail: err,
            });
        } else {
            steps.push(InstallStepOutcome {
                step: "plugins",
                status: if dry_run { "planned" } else { "ok" },
                detail: format!(
                    "{} ({})",
                    installed_names.join(", "),
                    if plan.enable_plugins {
                        "habilitados"
                    } else {
                        "instalados sin habilitar"
                    }
                ),
            });
        }
    }

    // 8. Inicialización de plantillas de hooks
    if !ok || plan.selected_hooks.is_empty() {
        steps.push(InstallStepOutcome {
            step: "hooks",
            status: "skipped",
            detail: if !ok {
                "Omitido por fallo previo".to_string()
            } else {
                "Sin hooks seleccionados".to_string()
            },
        });
    } else {
        let hooks_dir = hooks::default_hooks_dir();
        let mut hook_notes = Vec::new();
        let mut step_err = None;
        for ev in &plan.selected_hooks {
            match hooks::init_hooks_in(&hooks_dir, ev, None, plan.force, dry_run) {
                Ok(out) => hook_notes.push(format!(
                    "{}(+{},={})",
                    ev,
                    out.created.len(),
                    out.preserved.len()
                )),
                Err(e) => {
                    step_err = Some(e);
                    break;
                }
            }
        }
        if let Some(err) = step_err {
            ok = false;
            steps.push(InstallStepOutcome {
                step: "hooks",
                status: "failed",
                detail: err,
            });
        } else {
            steps.push(InstallStepOutcome {
                step: "hooks",
                status: if dry_run { "planned" } else { "ok" },
                detail: hook_notes.join(", "),
            });
        }
    }

    // 9. Apps satélite, completions Zsh y recarga IPC
    if !ok {
        steps.push(InstallStepOutcome {
            step: "post_sync",
            status: "skipped",
            detail: "Omitido por fallo previo".to_string(),
        });
    } else if dry_run {
        steps.push(InstallStepOutcome {
            step: "post_sync",
            status: "planned",
            detail: format!(
                "sync_apps={}, completions_zsh={}, reload_ipc={}",
                plan.sync_satellites, plan.refresh_completions, plan.reload_shell
            ),
        });
    } else {
        let _ = caps::load_caps(true);
        let synced_len = if plan.sync_satellites {
            let synced = wallpaper::sync_satellite_apps_for_config(repo_root);
            #[cfg(not(test))]
            {
                let pal = wallpaper::palette_for_config(repo_root);
                wallpaper::sync_hyprland_borders_for_palette(&pal);
            }
            synced.len()
        } else {
            0
        };
        if plan.refresh_completions {
            let zsh_cache = lifecycle::zsh_completion_cache_path();
            if let Some(parent) = zsh_cache.parent() {
                let _ = fs::create_dir_all(parent);
            }
            let script = completions::render_completion(CompletionShell::Zsh);
            let _ = theme::write_atomic_synced(&zsh_cache, script.as_bytes());
        }
        if plan.reload_shell {
            theme::notify_quickshell_reload(repo_root);
        }
        steps.push(InstallStepOutcome {
            step: "post_sync",
            status: "ok",
            detail: format!(
                "caps refrescadas, {synced_len} archivos satélite sincronizados, completions={}, reload={}",
                plan.refresh_completions, plan.reload_shell
            ),
        });
    }

    // 10. Greeter SDDM opcional (requiere opt-in explícito)
    if !ok || !plan.install_sddm_greeter {
        steps.push(InstallStepOutcome {
            step: "greeter",
            status: "skipped",
            detail: if !ok {
                "Omitido por fallo previo".to_string()
            } else {
                "No solicitado (opt-in explícito con --with-greeter o TUI)".to_string()
            },
        });
    } else {
        match greeter::install_greeter_action(repo_root, dry_run) {
            Ok(msg) => steps.push(InstallStepOutcome {
                step: "greeter",
                status: if dry_run { "planned" } else { "ok" },
                detail: msg,
            }),
            Err(e) => {
                ok = false;
                steps.push(InstallStepOutcome {
                    step: "greeter",
                    status: "failed",
                    detail: e,
                });
            }
        }
    }

    // 11. Cierre de snapshot Btrfs post-install
    if let Some(pre_id) = pre_snapshot_id
        && !dry_run
    {
        match snapshot::create_snapper_snapshot(
            &preflight.snapshot.selected_config,
            "post",
            Some(pre_id),
            "number",
            "nimbo: post-install",
            false,
            false,
        ) {
            Ok(out) => {
                post_snapshot_id = out.id;
                steps.push(InstallStepOutcome {
                    step: "snapshot_post",
                    status: "ok",
                    detail: format!(
                        "Snapshot post #{} emparejado con pre #{pre_id}",
                        out.id.unwrap_or(0)
                    ),
                });
            }
            Err(e) => {
                ok = false;
                steps.push(InstallStepOutcome {
                    step: "snapshot_post",
                    status: "failed",
                    detail: e,
                });
            }
        }
    } else {
        steps.push(InstallStepOutcome {
            step: "snapshot_post",
            status: if dry_run && plan.create_btrfs_snapshot {
                "planned"
            } else {
                "skipped"
            },
            detail: if dry_run && plan.create_btrfs_snapshot {
                format!(
                    "snapper --config {} create --type post --pre-number <PRE_ID> --description nimbo: post-install",
                    preflight.snapshot.selected_config
                )
            } else {
                "Sin snapshot pre activo".to_string()
            },
        });
    }

    InstallReport {
        ok,
        dry_run,
        non_interactive,
        cancelled: false,
        preflight: preflight.clone(),
        plan: plan.clone(),
        pre_snapshot_id,
        post_snapshot_id,
        backup_id,
        steps,
    }
}

fn handle_packages_step(
    sys: &SystemInfo,
    audit: &PackageAuditSummary,
    dry_run: bool,
    non_interactive: bool,
    allow_pkg_install_exec: bool,
) -> InstallStepOutcome {
    if audit.missing_native.is_empty() && audit.missing_aur.is_empty() {
        return InstallStepOutcome {
            step: "packages",
            status: "ok",
            detail: format!(
                "Todos los paquetes requeridos ya están instalados ({}/{})",
                audit.total_installed, audit.total_required
            ),
        };
    }

    match sys.family {
        DistroFamily::Arch => {
            if dry_run {
                return InstallStepOutcome {
                    step: "packages",
                    status: "planned",
                    detail: format!(
                        "Faltan {} nativos [{}], {} AUR [{}]",
                        audit.missing_native.len(),
                        audit.missing_native.join(" "),
                        audit.missing_aur.len(),
                        audit.missing_aur.join(" ")
                    ),
                };
            }
            if !allow_pkg_install_exec {
                return InstallStepOutcome {
                    step: "packages",
                    status: "skipped",
                    detail: format!(
                        "Ejecución de pacman omitida (pasa --install-pkgs). Nativos: {}",
                        audit.missing_native.join(" ")
                    ),
                };
            }
            if !audit.missing_native.is_empty() {
                let mut cmd = Command::new("sudo");
                cmd.args(["pacman", "-S", "--needed"]);
                if non_interactive {
                    cmd.arg("--noconfirm");
                }
                cmd.args(&audit.missing_native);
                match cmd.status() {
                    Ok(st) if st.success() => {}
                    Ok(st) => {
                        return InstallStepOutcome {
                            step: "packages",
                            status: "failed",
                            detail: format!("sudo pacman salió con código {:?}", st.code()),
                        };
                    }
                    Err(e) => {
                        return InstallStepOutcome {
                            step: "packages",
                            status: "failed",
                            detail: format!("Error ejecutando sudo pacman: {e}"),
                        };
                    }
                }
            }
            if !audit.missing_aur.is_empty() {
                if let Some(ref helper) = sys.aur_helper {
                    let mut cmd = Command::new(helper);
                    cmd.args(["-S", "--needed"]);
                    if non_interactive {
                        cmd.arg("--noconfirm");
                    }
                    cmd.args(&audit.missing_aur);
                    match cmd.status() {
                        Ok(st) if st.success() => {}
                        Ok(st) => {
                            return InstallStepOutcome {
                                step: "packages",
                                status: "failed",
                                detail: format!("{helper} salió con código {:?}", st.code()),
                            };
                        }
                        Err(e) => {
                            return InstallStepOutcome {
                                step: "packages",
                                status: "failed",
                                detail: format!("Error ejecutando {helper}: {e}"),
                            };
                        }
                    }
                } else {
                    return InstallStepOutcome {
                        step: "packages",
                        status: "ok",
                        detail: format!(
                            "Nativos instalados; sin helper AUR para: {}",
                            audit.missing_aur.join(" ")
                        ),
                    };
                }
            }
            InstallStepOutcome {
                step: "packages",
                status: "ok",
                detail: format!(
                    "Sincronizados {} nativos y {} AUR",
                    audit.missing_native.len(),
                    audit.missing_aur.len()
                ),
            }
        }
        DistroFamily::Fedora => {
            if dry_run {
                return InstallStepOutcome {
                    step: "packages",
                    status: "planned",
                    detail: format!(
                        "sudo dnf install --skip-unavailable {} (COPR: {})",
                        audit.missing_native.join(" "),
                        audit.copr_repos.join(", ")
                    ),
                };
            }
            if !allow_pkg_install_exec {
                return InstallStepOutcome {
                    step: "packages",
                    status: "skipped",
                    detail: format!(
                        "Ejecución de dnf omitida (pasa --install-pkgs): {}",
                        audit.missing_native.join(" ")
                    ),
                };
            }
            let mut cmd = Command::new("sudo");
            cmd.arg("dnf").arg("install").arg("--skip-unavailable");
            if non_interactive {
                cmd.arg("-y");
            }
            cmd.args(&audit.missing_native);
            match cmd.status() {
                Ok(st) if st.success() => InstallStepOutcome {
                    step: "packages",
                    status: "ok",
                    detail: format!("dnf install completado ({} pkgs)", audit.missing_native.len()),
                },
                Ok(st) => InstallStepOutcome {
                    step: "packages",
                    status: "failed",
                    detail: format!("sudo dnf salió con código {:?}", st.code()),
                },
                Err(e) => InstallStepOutcome {
                    step: "packages",
                    status: "failed",
                    detail: format!("Error ejecutando sudo dnf: {e}"),
                },
            }
        }
        DistroFamily::NixOS | DistroFamily::Unknown(_) => InstallStepOutcome {
            step: "packages",
            status: "skipped",
            detail: format!(
                "Distribución '{}' gestionada declarativamente; faltantes detectados: {}",
                sys.family.as_str(),
                audit.missing_native.join(", ")
            ),
        },
    }
}

fn apply_appearance_plan(repo_root: &Path, plan: &InstallPlan) -> Result<String, String> {
    theme::set_config_key_opts(repo_root, "appearance.theme", &plan.theme_polarity, false)?;
    match plan.color_mode.as_str() {
        "dynamic" => {
            theme::set_config_key_opts(repo_root, "appearance.dynamic_colors", "true", false)?;
        }
        "custom" => {
            theme::set_config_key_opts(repo_root, "appearance.dynamic_colors", "false", false)?;
            theme::set_config_key_opts(repo_root, "appearance.color_scheme", "custom", false)?;
        }
        scheme_id => {
            theme::set_config_key_opts(repo_root, "appearance.dynamic_colors", "false", false)?;
            theme::set_config_key_opts(repo_root, "appearance.color_scheme", scheme_id, false)?;
        }
    }
    Ok(format!(
        "theme={}, color_mode={}",
        plan.theme_polarity, plan.color_mode
    ))
}

pub fn run_install_cli(repo_root: &Path, cli: &InstallCliArgs, json: bool) {
    if cli.help {
        print_install_help();
        return;
    }

    let preflight = match collect_preflight(repo_root) {
        Ok(p) => p,
        Err(e) => emit_install_error(json, &e),
    };
    let mut plan = match build_default_plan(&preflight, cli) {
        Ok(p) => p,
        Err(e) => emit_install_error(json, &e),
    };

    let want_tui = !cli.non_interactive
        && !json
        && std::io::stdin().is_terminal()
        && std::io::stdout().is_terminal();

    let mut effective_dry_run = cli.dry_run;

    if want_tui {
        match run_interactive_tui(&preflight, plan.clone()) {
            Ok((TuiExitAction::Cancel, _)) => {
                println!("Instalación cancelada por el usuario (0 cambios realizados).");
                return;
            }
            Ok((TuiExitAction::DryRun, updated_plan)) => {
                plan = updated_plan;
                effective_dry_run = true;
            }
            Ok((TuiExitAction::Apply, updated_plan)) => {
                plan = updated_plan;
            }
            Err(e) => {
                eprintln!(
                    "Aviso TUI ({e}). Usa '--non-interactive' o '--dry-run --non-interactive'."
                );
                std::process::exit(1);
            }
        }
    } else if !cli.non_interactive && !cli.dry_run && !json {
        emit_install_error(
            false,
            "No hay terminal interactiva TTY. Ejecuta con '--non-interactive' o '--dry-run --non-interactive --json'.",
        );
    }

    let allow_pkg_exec = if want_tui {
        plan.install_packages
    } else {
        cli.install_pkgs
    };

    let report = execute_install_plan(
        &preflight,
        &plan,
        effective_dry_run,
        cli.non_interactive,
        allow_pkg_exec,
    );

    if json {
        println!("{}", report.to_json());
    } else {
        let tag = if report.dry_run { "[DRY-RUN] " } else { "" };
        println!("=== {tag}NIMBO INSTALL ({}) ===", report.preflight.sys.pretty_name);
        for st in &report.steps {
            println!("  [{:<7}] {:<15} : {}", st.status, st.step, st.detail);
        }
    }

    if !report.ok {
        std::process::exit(1);
    }
}

fn emit_install_error(json: bool, msg: &str) -> ! {
    if json {
        println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(msg));
    } else {
        eprintln!("{msg}");
    }
    std::process::exit(1);
}

fn print_install_help() {
    println!("Uso: nimbo install [opciones] [--json]");
    println!("  Asistente interactivo TUI guiado para desplegar Nimbo paso a paso.");
    println!();
    println!("Opciones:");
    println!("  --dry-run, --check         Simula el plan completo sin mutar disco ni sistema");
    println!("  --non-interactive, -y      Ejecuta sin TUI aplicando los parámetros indicados");
    println!("  --modules <csv>            Módulos de packages.toml (core,shell_ui,theming,cli_suite,optional_cli)");
    println!("  --install-pkgs             En --non-interactive permite instalar paquetes faltantes (pacman/AUR/dnf)");
    println!("  --skip-pkgs                Omite sincronización de paquetes");
    println!("  --skip-link                Omite el enlazado de dotfiles (nimbo link)");
    println!("  --skip-refresh             Omite refrescar nimbo.conf y hypr-user.lua");
    println!("  --no-backup                No crea respaldo local XDG previo");
    println!("  --no-snapshot              No crea snapshot Btrfs snapper pre/post");
    println!("  --no-reload                No envía reloadConfig IPC a Quickshell");
    println!("  --no-completions           No regenera ~/.cache/nimbo/completions.zsh");
    println!("  --theme <dark|light>       Polaridad inicial");
    println!("  --scheme <id|dynamic|custom> Esquema cromático inicial");
    println!("  --plugins <csv>            Instala plantillas del catálogo (pomodoro,world-clock,countdown,habits)");
    println!("  --enable-plugins           Habilita los plugins seleccionados en widgets.enabled_plugins");
    println!("  --hooks <csv|all>          Inicializa plantillas 0755 (theme-set,wallpaper-set,post-update)");
    println!("  --with-greeter             Instala también el greeter SDDM Qt6 (requiere pkexec/sudo)");
    println!("  --detect-apps              Fuerza aplicar apps comunes detectadas en tu distro sobre nimbo.conf");
    println!("  --no-detect-apps           No sobrescribe apps.* aunque nimbo.conf sea nuevo");
    println!("  --force                    Sobrescribe plantillas de plugins/hooks existentes");
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::codec::parse_json;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn unique_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = env::temp_dir().join(format!(
            "nimbo-installer-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn test_parse_install_args_valid_and_invalid() {
        let p = parse_install_args(&[
            "--dry-run".into(),
            "--non-interactive".into(),
            "--modules".into(),
            "core,shell_ui".into(),
            "--theme=dark".into(),
            "--scheme".into(),
            "tokyonight".into(),
            "--plugins=pomodoro,habits".into(),
            "--enable-plugins".into(),
            "--hooks".into(),
            "theme-set,post-update".into(),
            "--skip-pkgs".into(),
            "--no-snapshot".into(),
            "--with-greeter".into(),
        ])
        .expect("parse install args ok");

        assert!(p.dry_run);
        assert!(p.non_interactive);
        assert_eq!(p.modules, Some(vec!["core".into(), "shell_ui".into()]));
        assert_eq!(p.theme.as_deref(), Some("dark"));
        assert_eq!(p.scheme.as_deref(), Some("tokyonight"));
        assert_eq!(p.plugins, Some(vec!["pomodoro".into(), "habits".into()]));
        assert!(p.enable_plugins);
        assert_eq!(
            p.hooks,
            Some(vec!["theme-set".into(), "post-update".into()])
        );
        assert!(p.skip_pkgs);
        assert!(p.no_snapshot);
        assert!(p.with_greeter);
        assert_eq!(p.detect_apps, None);

        let d1 = parse_install_args(&["--detect-apps".into()]).unwrap();
        assert_eq!(d1.detect_apps, Some(true));
        let d2 = parse_install_args(&["--no-detect-apps".into()]).unwrap();
        assert_eq!(d2.detect_apps, Some(false));

        assert!(parse_install_args(&["--unknown".into()]).is_err());
        assert!(parse_install_args(&["--modules".into()]).is_err());
    }

    #[test]
    fn test_decode_key_bytes_arrows_control_and_ascii() {
        assert_eq!(decode_key_bytes(b"\x1b[A"), KeyEvent::Up);
        assert_eq!(decode_key_bytes(b"\x1bOB"), KeyEvent::Down);
        assert_eq!(decode_key_bytes(b"\x1b[C"), KeyEvent::Right);
        assert_eq!(decode_key_bytes(b"\x1b[D"), KeyEvent::Left);
        assert_eq!(decode_key_bytes(b"\x1b[Z"), KeyEvent::BackTab);
        assert_eq!(decode_key_bytes(b"\x1b"), KeyEvent::Esc);
        assert_eq!(decode_key_bytes(b"\x03"), KeyEvent::Interrupt);
        assert_eq!(decode_key_bytes(b" "), KeyEvent::Space);
        assert_eq!(decode_key_bytes(b"\r"), KeyEvent::Enter);
        assert_eq!(decode_key_bytes(b"q"), KeyEvent::Quit);
        assert_eq!(decode_key_bytes(b"d"), KeyEvent::DryRun);
        assert_eq!(decode_key_bytes(b"a"), KeyEvent::SelectAll);
        assert_eq!(decode_key_bytes(b"n"), KeyEvent::SelectNone);
    }

    #[test]
    fn test_truncate_chars_multibyte_utf8() {
        let txt = "Configuración y módulos — Marea Viva";
        let short = truncate_chars(txt, 14);
        assert_eq!(short.chars().count(), 14);
        assert!(short.ends_with('…'));
        assert_eq!(truncate_chars("hola", 10), "hola");
        assert_eq!(truncate_chars("áéíóú", 1), "…");
    }

    #[test]
    fn test_tui_state_navigation_toggles_and_utf8_rendering() {
        let repo_root = PathBuf::from(env!("CARGO_MANIFEST_DIR"));
        let preflight = collect_preflight(&repo_root).expect("preflight ok");
        let cli = parse_install_args(&["--skip-pkgs".into()]).unwrap();
        let plan = build_default_plan(&preflight, &cli).expect("plan ok");
        let mut app = TuiApp::new(&preflight, plan);

        assert_eq!(app.step, 0);
        assert!(!app.plan.install_sddm_greeter);

        // Paso 0 -> Paso 1 -> alternar todos los módulos y comprobar frame pequeño
        assert_eq!(app.handle_key(KeyEvent::Right, &preflight), None);
        assert_eq!(app.step, 1);
        assert_eq!(app.handle_key(KeyEvent::SelectAll, &preflight), None);
        assert_eq!(app.plan.selected_modules.len(), app.module_names.len());
        let f_small = app.render(&preflight, 22, 64, false);
        assert!(f_small.contains("2/6 Módulos"));

        // Paso 2: alternar polaridad y elegir esquema tokyonight
        assert_eq!(app.handle_key(KeyEvent::Right, &preflight), None);
        assert_eq!(app.step, 2);
        let prev_pol = app.plan.theme_polarity.clone();
        assert_eq!(app.handle_key(KeyEvent::Space, &preflight), None);
        assert_ne!(app.plan.theme_polarity, prev_pol);
        // cursor 3 = primer esquema curado (nimbo-tinta), cursor 6 = tokyonight
        app.cursor = 6;
        assert_eq!(app.handle_key(KeyEvent::Space, &preflight), None);
        assert_eq!(app.plan.color_mode, CURATED_SCHEMES[3].id);

        // Paso 3: seleccionar todos plugins + hooks
        assert_eq!(app.handle_key(KeyEvent::Right, &preflight), None);
        assert_eq!(app.step, 3);
        assert_eq!(app.handle_key(KeyEvent::SelectAll, &preflight), None);
        assert_eq!(app.plan.selected_plugins.len(), PLUGIN_CATALOG.len());
        assert_eq!(app.plan.selected_hooks.len(), HookEvent::ALL.len());

        // Paso 4: greeter off por defecto -> toggle a true
        assert_eq!(app.handle_key(KeyEvent::Right, &preflight), None);
        assert_eq!(app.step, 4);
        app.cursor = 5;
        assert_eq!(app.handle_key(KeyEvent::Space, &preflight), None);
        assert!(app.plan.install_sddm_greeter);

        // Paso 5: confirmación + tecla DryRun
        assert_eq!(app.handle_key(KeyEvent::Right, &preflight), None);
        assert_eq!(app.step, 5);
        let f_wide = app.render(&preflight, 34, 110, true);
        assert!(f_wide.contains("Resumen del plan"));
        assert_eq!(
            app.handle_key(KeyEvent::DryRun, &preflight),
            Some(TuiExitAction::DryRun)
        );
    }

    #[test]
    fn test_tui_header_preserves_step_title_with_long_distro_name() {
        let repo_root = PathBuf::from(env!("CARGO_MANIFEST_DIR"));
        let mut preflight = collect_preflight(&repo_root).expect("preflight ok");
        let cli = parse_install_args(&["--skip-pkgs".into()]).unwrap();
        let plan = build_default_plan(&preflight, &cli).expect("plan ok");
        let mut app = TuiApp::new(&preflight, plan);

        for distro in [
            "Fedora Linux 41 (Workstation Edition)",
            "Ubuntu 24.04.3 LTS",
        ] {
            preflight.sys.pretty_name = distro.to_string();
            for (step, expected_badge) in [(1, "[2/6 Módulos]"), (5, "[6/6 Confirmación]")] {
                app.step = step;
                for cols in [64usize, 58usize] {
                    let frame = app.render(&preflight, 22, cols, false);
                    assert!(
                        frame.contains(expected_badge),
                        "Faltó {expected_badge} para distro '{distro}' con cols={cols}:\n{frame}"
                    );
                    let expected_width = cols.clamp(58, 120);
                    for (idx, line) in frame.lines().enumerate() {
                        assert_eq!(
                            line.chars().count(),
                            expected_width,
                            "Ancho inesperado en línea {idx} con cols={cols}: {line}"
                        );
                    }
                }
            }
        }
    }

    #[test]
    fn test_execute_install_plan_dry_run_is_readonly_and_valid_json() {
        let tmp = unique_temp_dir("dryrun");
        let defaults_dir = tmp.join("dots/nimbo");
        let man_dir = tmp.join("manifests");
        fs::create_dir_all(&defaults_dir).unwrap();
        fs::create_dir_all(&man_dir).unwrap();

        fs::write(
            defaults_dir.join("defaults.conf"),
            "appearance {\n    theme = dark\n    dynamic_colors = true\n    color_scheme = custom\n    accent = #F52E3E\n}\nbar {\n    position = bottom\n}\nwidgets {\n    enabled_plugins = \n}\n",
        )
        .unwrap();
        fs::write(
            man_dir.join("packages.toml"),
            "[meta]\nproject = \"nimbo\"\n\n[modules.core]\ndescription = \"Core\"\narch = [\"bash\"]\n\n[[links]]\nmodule = \"sample\"\nsource = \"dots/nimbo/defaults.conf\"\ntarget = \"~/.nimbo-nonexistent-dry-run-test\"\n",
        )
        .unwrap();

        let preflight = collect_preflight(&tmp).expect("preflight ok");
        let cli = parse_install_args(&[
            "--dry-run".into(),
            "--non-interactive".into(),
            "--skip-pkgs".into(),
            "--theme=dark".into(),
            "--scheme=nimbo-oro".into(),
            "--plugins=pomodoro,habits".into(),
            "--enable-plugins".into(),
            "--hooks=all".into(),
        ])
        .expect("args ok");
        let plan = build_default_plan(&preflight, &cli).expect("plan ok");
        let report = execute_install_plan(&preflight, &plan, true, true, false);

        assert!(report.ok);
        assert!(report.dry_run);
        assert!(!tmp.join("dots/nimbo/nimbo.conf").exists());
        assert!(!tmp.join("state").exists());

        let parsed = parse_json(&report.to_json()).expect("valid JSON");
        assert_eq!(parsed.get("ok").and_then(|v| v.as_bool()), Some(true));
        assert_eq!(parsed.get("dry_run").and_then(|v| v.as_bool()), Some(true));

        let _ = fs::remove_dir_all(&tmp);
    }

    #[test]
    fn test_detect_common_apps_across_distros_and_desktops() {
        let fedora_gnome = detect_common_apps_with(
            &DistroFamily::Fedora,
            "GNOME",
            false,
            |b| matches!(b, "nautilus" | "gnome-terminal" | "firefox" | "vim" | "rhythmbox" | "discord"),
        );
        assert_eq!(fedora_gnome.files, "nautilus");
        assert_eq!(fedora_gnome.terminal, "gnome-terminal");
        assert_eq!(fedora_gnome.browser, "firefox");
        assert_eq!(fedora_gnome.code, "gnome-terminal -e vim");
        assert_eq!(fedora_gnome.music, "rhythmbox");
        assert_eq!(fedora_gnome.chat, "discord");

        let arch_kde = detect_common_apps_with(
            &DistroFamily::Arch,
            "KDE",
            false,
            |b| matches!(b, "dolphin" | "konsole" | "chromium" | "nvim" | "elisa" | "telegram-desktop"),
        );
        assert_eq!(arch_kde.files, "dolphin");
        assert_eq!(arch_kde.terminal, "konsole");
        assert_eq!(arch_kde.browser, "chromium");
        assert_eq!(arch_kde.code, "konsole -e nvim");
        assert_eq!(arch_kde.music, "elisa");
        assert_eq!(arch_kde.chat, "telegram-desktop");

        let minimal_cli = detect_common_apps_with(&DistroFamily::Arch, "", true, |_| false);
        assert_eq!(minimal_cli.files, "kitty -e yazi");
        assert_eq!(minimal_cli.terminal, "kitty");
        assert_eq!(minimal_cli.browser, "firefox");
        assert_eq!(minimal_cli.code, "kitty -e nvim");
        assert_eq!(minimal_cli.music, "vlc");
        assert_eq!(minimal_cli.chat, "");

        let repo_root = PathBuf::from(env!("CARGO_MANIFEST_DIR"));
        let mut preflight = collect_preflight(&repo_root).expect("preflight ok");
        preflight.user_conf_existed = true;
        let default_cli = parse_install_args(&["--skip-pkgs".into()]).unwrap();
        let p_default = build_default_plan(&preflight, &default_cli).unwrap();
        assert!(!p_default.apply_detected_apps);

        let forced_cli = parse_install_args(&["--skip-pkgs".into(), "--detect-apps".into()]).unwrap();
        let p_forced = build_default_plan(&preflight, &forced_cli).unwrap();
        assert!(p_forced.apply_detected_apps);
    }
}
