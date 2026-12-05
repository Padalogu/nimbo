use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::Path;
use std::process::Command;

use crate::caps;
use crate::manifest::{Manifest, ModuleSpec};

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum DistroFamily {
    Arch,
    Fedora,
    NixOS,
    Unknown(String),
}

impl DistroFamily {
    pub fn as_str(&self) -> &str {
        match self {
            Self::Arch => "arch",
            Self::Fedora => "fedora",
            Self::NixOS => "nixos",
            Self::Unknown(s) => s.as_str(),
        }
    }
}

#[derive(Debug, Clone)]
pub struct SystemInfo {
    pub distro_id: String,
    pub pretty_name: String,
    pub family: DistroFamily,
    pub kernel: String,
    pub cpu_model: String,
    pub cpu_threads: u32,
    pub user_host: String,
    pub mem_total_mib: u64,
    pub mem_used_mib: u64,
    pub mem_avail_mib: u64,
    pub aur_helper: Option<String>,
}

pub fn detect_system() -> SystemInfo {
    let os_release = fs::read_to_string("/etc/os-release").unwrap_or_default();
    let mut kv = BTreeMap::new();
    for line in os_release.lines() {
        if let Some((k, v)) = line.split_once('=') {
            kv.insert(k.trim().to_string(), v.trim().trim_matches('"').to_string());
        }
    }

    let distro_id = kv
        .get("ID")
        .cloned()
        .unwrap_or_else(|| "unknown".to_string());
    let pretty_name = kv
        .get("PRETTY_NAME")
        .cloned()
        .unwrap_or_else(|| distro_id.clone());
    let id_like = kv.get("ID_LIKE").cloned().unwrap_or_default();

    let family = match distro_id.as_str() {
        "cachyos" | "arch" | "endeavouros" | "manjaro" => DistroFamily::Arch,
        "fedora" => DistroFamily::Fedora,
        "nixos" => DistroFamily::NixOS,
        _ if id_like.contains("arch") => DistroFamily::Arch,
        _ if id_like.contains("fedora") || id_like.contains("rhel") => DistroFamily::Fedora,
        other => DistroFamily::Unknown(other.to_string()),
    };

    let kernel = fs::read_to_string("/proc/sys/kernel/osrelease")
        .unwrap_or_else(|_| "unknown".to_string())
        .trim()
        .to_string();

    let (mem_total_mib, mem_used_mib, mem_avail_mib) = read_meminfo();
    let (cpu_model, cpu_threads) = read_cpuinfo();
    let user = std::env::var("USER").unwrap_or_else(|_| "usuario".to_string());
    let host = fs::read_to_string("/etc/hostname")
        .unwrap_or_else(|_| "linux".to_string())
        .trim()
        .to_string();
    let user_host = format!("{user}@{host}");

    let aur_helper = ["paru", "yay"]
        .into_iter()
        .find(|cmd| which_exists(cmd))
        .map(String::from);

    SystemInfo {
        distro_id,
        pretty_name,
        family,
        kernel,
        cpu_model,
        cpu_threads,
        user_host,
        mem_total_mib,
        mem_used_mib,
        mem_avail_mib,
        aur_helper,
    }
}

pub fn which_exists(binary: &str) -> bool {
    if let Some(hit) = caps::cached_tracked_binary_exists(binary) {
        return hit;
    }
    if let Ok(path_var) = std::env::var("PATH") {
        for dir in path_var.split(':').filter(|s| !s.is_empty()) {
            let candidate = Path::new(dir).join(binary);
            if let Ok(meta) = fs::metadata(&candidate)
                && meta.is_file()
                && (meta.permissions().mode() & 0o111 != 0)
            {
                return true;
            }
        }
    }
    false
}

fn read_meminfo() -> (u64, u64, u64) {
    let content = fs::read_to_string("/proc/meminfo").unwrap_or_default();
    let mut total_kib = 0u64;
    let mut avail_kib = 0u64;

    for line in content.lines() {
        if let Some(rest) = line.strip_prefix("MemTotal:") {
            total_kib = parse_kib(rest);
        } else if let Some(rest) = line.strip_prefix("MemAvailable:") {
            avail_kib = parse_kib(rest);
        }
    }

    let total_mib = total_kib / 1024;
    let avail_mib = avail_kib / 1024;
    let used_mib = total_mib.saturating_sub(avail_mib);
    (total_mib, used_mib, avail_mib)
}

fn parse_kib(s: &str) -> u64 {
    s.split_whitespace()
        .next()
        .and_then(|v| v.parse::<u64>().ok())
        .unwrap_or(0)
}

fn read_cpuinfo() -> (String, u32) {
    let content = fs::read_to_string("/proc/cpuinfo").unwrap_or_default();
    let mut model = String::from("CPU");
    let mut threads = 0u32;
    for line in content.lines() {
        if line.starts_with("processor") {
            threads += 1;
        } else if model == "CPU"
            && let Some((_, val)) = line.split_once(':')
            && line.starts_with("model name")
        {
            model = val.trim().to_string();
        }
    }
    (model, threads.max(1))
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ModulePackageAudit {
    pub name: String,
    pub optional: bool,
    pub description: String,
    pub native: Vec<String>,
    pub aur: Vec<String>,
    pub copr: Vec<String>,
    pub installed: Vec<String>,
    pub missing_native: Vec<String>,
    pub missing_aur: Vec<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PackageAuditSummary {
    pub checker: &'static str,
    pub modules: Vec<ModulePackageAudit>,
    pub total_required: usize,
    pub total_installed: usize,
    pub missing_native: Vec<String>,
    pub missing_aur: Vec<String>,
    pub copr_repos: Vec<String>,
}

pub fn native_pkgs_for_family<'a>(spec: &'a ModuleSpec, family: &DistroFamily) -> &'a [String] {
    match family {
        DistroFamily::Arch | DistroFamily::Unknown(_) => &spec.arch,
        DistroFamily::Fedora => &spec.fedora,
        DistroFamily::NixOS => &spec.nix,
    }
}

pub fn package_fallback_binary(pkg: &str) -> Option<&str> {
    match pkg {
        "hyprland" => Some("Hyprland"),
        "neovim" => Some("nvim"),
        "ripgrep" => Some("rg"),
        "fd" | "fd-find" => Some("fd"),
        "wl-clipboard" => Some("wl-copy"),
        "imagemagick" | "ImageMagick" => Some("magick"),
        "libnotify" => Some("notify-send"),
        "trash-cli" => Some("trash-put"),
        "iproute2" | "iproute" => Some("ip"),
        "iputils" => Some("ping"),
        "alsa-utils" => Some("amixer"),
        "libpulse" | "pulseaudio-utils" | "libpulseaudio" => Some("pactl"),
        "networkmanager" | "NetworkManager" => Some("nmcli"),
        "bluez" | "bluez-utils" => Some("bluetoothctl"),
        "sqlite" => Some("sqlite3"),
        "quickshell-git" | "quickshell" => Some("quickshell"),
        "waywallen-bin" | "waywallen" => Some("waywallen"),
        "power-profiles-daemon" => Some("powerprofilesctl"),
        "zbar" => Some("zbarimg"),
        other if !other.contains('.') && !other.starts_with("ttf-") && !other.starts_with("qt6") => {
            Some(other)
        }
        _ => None,
    }
}

pub fn detect_installed_packages(
    family: &DistroFamily,
    candidates: &[String],
) -> (&'static str, BTreeSet<String>) {
    let mut installed = BTreeSet::new();
    if candidates.is_empty() {
        return ("none", installed);
    }

    if (matches!(family, DistroFamily::Arch) || which_exists("pacman"))
        && let Ok(out) = Command::new("pacman").arg("-Qq").output()
        && out.status.success()
    {
        let exact_set: BTreeSet<String> = String::from_utf8_lossy(&out.stdout)
            .lines()
            .map(|l| l.trim().to_string())
            .filter(|s| !s.is_empty())
            .collect();

        let mut unresolved = Vec::new();
        for c in candidates {
            if exact_set.contains(c) {
                installed.insert(c.clone());
            } else {
                unresolved.push(c.clone());
            }
        }

        // Resolver proveedores virtuales (provides) en una sola llamada con `pacman -T`
        if !unresolved.is_empty()
            && let Ok(t_out) = Command::new("pacman").arg("-T").args(&unresolved).output()
        {
            let missing_virtual: BTreeSet<String> = String::from_utf8_lossy(&t_out.stdout)
                .lines()
                .map(|l| l.trim().to_string())
                .collect();
            for u in unresolved {
                if !missing_virtual.contains(&u) {
                    installed.insert(u);
                }
            }
        }
        return ("pacman", installed);
    }

    if matches!(family, DistroFamily::Fedora)
        && which_exists("rpm")
        && let Ok(out) = Command::new("rpm")
            .args(["-qa", "--qf", "%{NAME}\n"])
            .output()
        && out.status.success()
    {
        let rpm_set: BTreeSet<String> = String::from_utf8_lossy(&out.stdout)
            .lines()
            .map(|l| l.trim().to_string())
            .filter(|s| !s.is_empty())
            .collect();
        for c in candidates {
            if rpm_set.contains(c) {
                installed.insert(c.clone());
            }
        }
        return ("rpm", installed);
    }

    for c in candidates {
        if let Some(bin) = package_fallback_binary(c)
            && (which_exists(bin) || (bin == "awww" && which_exists("swww")))
        {
            installed.insert(c.clone());
        }
    }
    ("command-v", installed)
}

pub fn audit_manifest_packages(
    manifest: &Manifest,
    family: &DistroFamily,
    selected_modules: Option<&[String]>,
) -> PackageAuditSummary {
    let mut detect_candidates = Vec::new();
    let mut seen_detect = BTreeSet::new();

    for spec in manifest.modules.values() {
        for p in native_pkgs_for_family(spec, family) {
            if seen_detect.insert(p.clone()) {
                detect_candidates.push(p.clone());
            }
        }
        if matches!(family, DistroFamily::Arch | DistroFamily::Unknown(_)) {
            for p in &spec.aur {
                if seen_detect.insert(p.clone()) {
                    detect_candidates.push(p.clone());
                }
            }
        }
    }

    let (checker, installed_set) = detect_installed_packages(family, &detect_candidates);

    let mut modules = Vec::new();
    let mut missing_native_dedup = Vec::new();
    let mut seen_missing_native = BTreeSet::new();
    let mut missing_aur_dedup = Vec::new();
    let mut seen_missing_aur = BTreeSet::new();
    let mut copr_dedup = Vec::new();
    let mut seen_copr = BTreeSet::new();
    let mut seen_required_all = BTreeSet::new();
    let mut seen_installed_all = BTreeSet::new();

    for (name, spec) in &manifest.modules {
        let native_slice = native_pkgs_for_family(spec, family);
        let aur_slice: Vec<String> =
            if matches!(family, DistroFamily::Arch | DistroFamily::Unknown(_)) {
                spec.aur.clone()
            } else {
                Vec::new()
            };
        let copr_slice: Vec<String> = if matches!(family, DistroFamily::Fedora) {
            spec.copr.clone()
        } else {
            Vec::new()
        };

        let mut mod_installed = Vec::new();
        let mut mod_missing_native = Vec::new();
        let mut mod_missing_aur = Vec::new();

        for p in native_slice {
            if installed_set.contains(p) {
                mod_installed.push(p.clone());
            } else {
                mod_missing_native.push(p.clone());
            }
        }
        for p in &aur_slice {
            if installed_set.contains(p) {
                mod_installed.push(p.clone());
            } else {
                mod_missing_aur.push(p.clone());
            }
        }

        let selected = match selected_modules {
            Some(sel) => sel.iter().any(|s| s == name),
            None => !spec.optional,
        };
        if selected {
            for p in native_slice {
                seen_required_all.insert(p.clone());
                if installed_set.contains(p) {
                    seen_installed_all.insert(p.clone());
                } else if seen_missing_native.insert(p.clone()) {
                    missing_native_dedup.push(p.clone());
                }
            }
            for p in &aur_slice {
                seen_required_all.insert(p.clone());
                if installed_set.contains(p) {
                    seen_installed_all.insert(p.clone());
                } else if seen_missing_aur.insert(p.clone()) {
                    missing_aur_dedup.push(p.clone());
                }
            }
            for r in &copr_slice {
                if seen_copr.insert(r.clone()) {
                    copr_dedup.push(r.clone());
                }
            }
        }

        modules.push(ModulePackageAudit {
            name: name.clone(),
            optional: spec.optional,
            description: spec.description.clone(),
            native: native_slice.to_vec(),
            aur: aur_slice,
            copr: copr_slice,
            installed: mod_installed,
            missing_native: mod_missing_native,
            missing_aur: mod_missing_aur,
        });
    }

    PackageAuditSummary {
        checker,
        modules,
        total_required: seen_required_all.len(),
        total_installed: seen_installed_all.len(),
        missing_native: missing_native_dedup,
        missing_aur: missing_aur_dedup,
        copr_repos: copr_dedup,
    }
}

#[cfg(test)]
mod tests {
    use super::package_fallback_binary;

    #[test]
    fn test_iproute_fallback_binary_supports_arch_fedora_and_nix() {
        assert_eq!(package_fallback_binary("iproute2"), Some("ip"));
        assert_eq!(package_fallback_binary("iproute"), Some("ip"));
    }
}
