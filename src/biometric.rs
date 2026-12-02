use std::collections::BTreeSet;
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::codec::{JsonValue, json_escape, parse_json};
use crate::system::{DistroFamily, SystemInfo, detect_system, which_exists};
use crate::theme;

pub const BIOMETRIC_SETUP_CLASS: &str = "nimbo-biometric-setup";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BiometricKind {
    Fprint,
    Howdy,
}

impl BiometricKind {
    pub fn parse(raw: &str) -> Result<Self, String> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "fprint" | "fprintd" | "fingerprint" | "huella" => Ok(Self::Fprint),
            "howdy" | "face" | "ir" | "facial" => Ok(Self::Howdy),
            other => Err(format!(
                "Tipo biométrico desconocido: '{other}'. Usa 'fprint' o 'howdy'."
            )),
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Fprint => "fprint",
            Self::Howdy => "howdy",
        }
    }

    pub fn label(self) -> &'static str {
        match self {
            Self::Fprint => "Huella dactilar (fprintd)",
            Self::Howdy => "Reconocimiento facial IR (Howdy)",
        }
    }

    pub fn primary_pkg_name(self) -> &'static str {
        match self {
            Self::Fprint => "fprintd",
            Self::Howdy => "howdy",
        }
    }

    pub fn config_key(self) -> &'static str {
        match self {
            Self::Fprint => "power.biometric_fprint",
            Self::Howdy => "power.biometric_howdy",
        }
    }

    pub fn cli_bin(self) -> &'static str {
        match self {
            Self::Fprint => "fprintd-list",
            Self::Howdy => "howdy",
        }
    }

    pub fn pam_lib_name(self) -> &'static str {
        match self {
            Self::Fprint => "pam_fprintd.so",
            Self::Howdy => "pam_howdy.so",
        }
    }

    pub fn nix_hint(self) -> &'static str {
        match self {
            Self::Fprint => "services.fprintd.enable = true;",
            Self::Howdy => "services.howdy.enable = true;",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum BiometricDistroFamily {
    Arch,
    Fedora,
    Debian,
    NixOS,
    Unknown(String),
}

impl BiometricDistroFamily {
    pub fn as_str(&self) -> &str {
        match self {
            Self::Arch => "arch",
            Self::Fedora => "fedora",
            Self::Debian => "debian",
            Self::NixOS => "nixos",
            Self::Unknown(s) if !s.is_empty() => s.as_str(),
            Self::Unknown(_) => "unknown",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CommandSpec {
    pub program: String,
    pub args: Vec<String>,
}

impl CommandSpec {
    pub fn new(program: impl Into<String>, args: Vec<String>) -> Self {
        Self {
            program: program.into(),
            args,
        }
    }

    pub fn display_line(&self) -> String {
        if self.args.is_empty() {
            return self.program.clone();
        }
        let formatted_args = self
            .args
            .iter()
            .map(|arg| shell_quote_for_display(arg))
            .collect::<Vec<_>>()
            .join(" ");
        format!("{} {}", self.program, formatted_args)
    }
}

fn shell_quote_for_display(arg: &str) -> String {
    if !arg.is_empty()
        && arg
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, '-' | '_' | '.' | '/' | ':' | '='))
    {
        return arg.to_string();
    }
    let escaped = arg.replace('\'', "'\"'\"'");
    format!("'{escaped}'")
}

#[derive(Debug, Clone)]
pub struct BiometricKindStatus {
    pub kind: BiometricKind,
    pub pkg_name: String,
    pub installed_pkg_name: Option<String>,
    pub pkg_installed: bool,
    pub cli_installed: bool,
    pub pam_module_installed: bool,
    pub hardware_available: bool,
    pub hardware_label: Option<String>,
    pub enrolled: bool,
    pub enrolled_count: usize,
    pub enabled_in_conf: bool,
    pub ready: bool,
    pub install_method: String,
    pub distro_family: BiometricDistroFamily,
    pub distro_id: String,
    pub aur_helper: Option<String>,
}

impl BiometricKindStatus {
    pub fn to_json(&self) -> String {
        let installed_pkg_json = opt_str_json(self.installed_pkg_name.as_deref());
        let hw_label_json = opt_str_json(self.hardware_label.as_deref());
        let aur_json = opt_str_json(self.aur_helper.as_deref());
        format!(
            "{{\"kind\":\"{}\",\"label\":\"{}\",\"pkg_name\":\"{}\",\"installed_pkg_name\":{},\"pkg_installed\":{},\"cli_installed\":{},\"pam_module_installed\":{},\"hardware_available\":{},\"hardware_label\":{},\"enrolled\":{},\"enrolled_count\":{},\"enabled_in_conf\":{},\"ready\":{},\"install_method\":\"{}\",\"distro_family\":\"{}\",\"distro_id\":\"{}\",\"aur_helper\":{}}}",
            self.kind.as_str(),
            json_escape(self.kind.label()),
            json_escape(&self.pkg_name),
            installed_pkg_json,
            self.pkg_installed,
            self.cli_installed,
            self.pam_module_installed,
            self.hardware_available,
            hw_label_json,
            self.enrolled,
            self.enrolled_count,
            self.enabled_in_conf,
            self.ready,
            json_escape(&self.install_method),
            json_escape(self.distro_family.as_str()),
            json_escape(&self.distro_id),
            aur_json,
        )
    }
}

#[derive(Debug, Clone)]
pub struct BiometricStatusReport {
    pub distro_id: String,
    pub distro_family: BiometricDistroFamily,
    pub aur_helper: Option<String>,
    pub terminal: Option<String>,
    pub fprint: BiometricKindStatus,
    pub howdy: BiometricKindStatus,
}

impl BiometricStatusReport {
    pub fn by_kind(&self, kind: BiometricKind) -> &BiometricKindStatus {
        match kind {
            BiometricKind::Fprint => &self.fprint,
            BiometricKind::Howdy => &self.howdy,
        }
    }

    pub fn to_json(&self) -> String {
        format!(
            "{{\"distro_id\":\"{}\",\"distro_family\":\"{}\",\"aur_helper\":{},\"terminal\":{},\"fprint\":{},\"howdy\":{}}}",
            json_escape(&self.distro_id),
            json_escape(self.distro_family.as_str()),
            opt_str_json(self.aur_helper.as_deref()),
            opt_str_json(self.terminal.as_deref()),
            self.fprint.to_json(),
            self.howdy.to_json(),
        )
    }
}

#[derive(Debug, Clone)]
pub struct BiometricActionOutcome {
    pub ok: bool,
    pub action: String,
    pub kind: BiometricKind,
    pub dry_run: bool,
    pub enabled_in_conf: bool,
    pub pkg_installed: bool,
    pub pkg_changed: bool,
    pub pkg_removed: bool,
    pub cli_installed: bool,
    pub hardware_available: bool,
    pub enrolled: bool,
    pub enrolled_count: usize,
    pub distro_family: BiometricDistroFamily,
    pub install_method: String,
    pub commands: Vec<String>,
    pub message: String,
}

impl BiometricActionOutcome {
    pub fn from_status(
        action: &str,
        st: &BiometricKindStatus,
        ok: bool,
        dry_run: bool,
        message: impl Into<String>,
    ) -> Self {
        Self {
            ok,
            action: action.to_string(),
            kind: st.kind,
            dry_run,
            enabled_in_conf: st.enabled_in_conf,
            pkg_installed: st.pkg_installed,
            pkg_changed: false,
            pkg_removed: false,
            cli_installed: st.cli_installed,
            hardware_available: st.hardware_available,
            enrolled: st.enrolled,
            enrolled_count: st.enrolled_count,
            distro_family: st.distro_family.clone(),
            install_method: st.install_method.clone(),
            commands: Vec::new(),
            message: message.into(),
        }
    }

    pub fn to_json(&self) -> String {
        let cmds_json = self
            .commands
            .iter()
            .map(|c| format!("\"{}\"", json_escape(c)))
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"ok\":{},\"error\":{},\"action\":\"{}\",\"kind\":\"{}\",\"dry_run\":{},\"enabled_in_conf\":{},\"pkg_installed\":{},\"pkg_changed\":{},\"pkg_removed\":{},\"cli_installed\":{},\"hardware_available\":{},\"enrolled\":{},\"enrolled_count\":{},\"distro_family\":\"{}\",\"install_method\":\"{}\",\"commands\":[{}],\"message\":\"{}\"}}",
            self.ok,
            !self.ok,
            json_escape(&self.action),
            self.kind.as_str(),
            self.dry_run,
            self.enabled_in_conf,
            self.pkg_installed,
            self.pkg_changed,
            self.pkg_removed,
            self.cli_installed,
            self.hardware_available,
            self.enrolled,
            self.enrolled_count,
            json_escape(self.distro_family.as_str()),
            json_escape(&self.install_method),
            cmds_json,
            json_escape(&self.message),
        )
    }
}

fn opt_str_json(val: Option<&str>) -> String {
    val.map(|s| format!("\"{}\"", json_escape(s)))
        .unwrap_or_else(|| "null".to_string())
}

pub fn resolve_distro_family_from(
    base_family: &DistroFamily,
    distro_id: &str,
    id_like: &str,
    has_pacman: bool,
    has_dnf: bool,
    has_apt_get: bool,
    has_nixos_marker: bool,
) -> BiometricDistroFamily {
    if matches!(base_family, DistroFamily::NixOS) || has_nixos_marker {
        return BiometricDistroFamily::NixOS;
    }
    if matches!(base_family, DistroFamily::Arch) {
        return BiometricDistroFamily::Arch;
    }
    if matches!(base_family, DistroFamily::Fedora) {
        return BiometricDistroFamily::Fedora;
    }

    let id_lower = distro_id.trim().to_ascii_lowercase();
    let like_lower = id_like.trim().to_ascii_lowercase();
    if matches!(
        id_lower.as_str(),
        "debian" | "ubuntu" | "pop" | "linuxmint" | "elementary" | "kali" | "zorin" | "neon" | "mx"
    ) || like_lower.contains("debian")
        || like_lower.contains("ubuntu")
    {
        return BiometricDistroFamily::Debian;
    }

    if has_pacman {
        return BiometricDistroFamily::Arch;
    }
    if has_dnf {
        return BiometricDistroFamily::Fedora;
    }
    if has_apt_get {
        return BiometricDistroFamily::Debian;
    }

    BiometricDistroFamily::Unknown(distro_id.to_string())
}

fn read_os_release_id_like() -> String {
    let raw = fs::read_to_string("/etc/os-release").unwrap_or_default();
    for line in raw.lines() {
        if let Some((k, v)) = line.split_once('=')
            && k.trim() == "ID_LIKE"
        {
            return v.trim().trim_matches('"').to_string();
        }
    }
    String::new()
}

pub fn detect_biometric_distro(sys: &SystemInfo) -> BiometricDistroFamily {
    let id_like = read_os_release_id_like();
    resolve_distro_family_from(
        &sys.family,
        &sys.distro_id,
        &id_like,
        which_exists("pacman"),
        which_exists("dnf"),
        which_exists("apt-get"),
        Path::new("/etc/NIXOS").exists(),
    )
}

pub fn detect_interactive_terminal() -> Option<String> {
    ["kitty", "foot", "alacritty"]
        .into_iter()
        .find(|bin| which_exists(bin))
        .map(String::from)
}

pub fn wrap_in_terminal_cmd(terminal: &str, title: &str, bash_script: &str) -> CommandSpec {
    let args = match terminal {
        "foot" => vec![
            "--app-id".to_string(),
            BIOMETRIC_SETUP_CLASS.to_string(),
            "--title".to_string(),
            title.to_string(),
            "bash".to_string(),
            "-lc".to_string(),
            bash_script.to_string(),
        ],
        // kitty y alacritty comparten `--class`, `--title` y `-e`.
        _ => vec![
            "--class".to_string(),
            BIOMETRIC_SETUP_CLASS.to_string(),
            "--title".to_string(),
            title.to_string(),
            "-e".to_string(),
            "bash".to_string(),
            "-lc".to_string(),
            bash_script.to_string(),
        ],
    };
    CommandSpec::new(terminal, args)
}

fn current_username() -> String {
    env::var("USER")
        .or_else(|_| env::var("LOGNAME"))
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "root".to_string())
}

fn has_pam_module(lib_name: &str) -> bool {
    [
        "/usr/lib/security",
        "/lib/security",
        "/usr/lib64/security",
        "/lib64/security",
        "/usr/lib/x86_64-linux-gnu/security",
        "/lib/x86_64-linux-gnu/security",
        "/run/current-system/sw/lib/security",
    ]
    .iter()
    .any(|dir| Path::new(dir).join(lib_name).exists())
}

fn query_pacman_installed_set() -> Option<BTreeSet<String>> {
    let out = Command::new("pacman").arg("-Qq").output().ok()?;
    if !out.status.success() {
        return None;
    }
    Some(
        String::from_utf8_lossy(&out.stdout)
            .lines()
            .map(|l| l.trim().to_string())
            .filter(|s| !s.is_empty())
            .collect(),
    )
}

fn query_installed_package(
    family: &BiometricDistroFamily,
    pacman_set: Option<&BTreeSet<String>>,
    candidates: &[&str],
    cli_installed: bool,
    pam_installed: bool,
    primary_pkg: &str,
) -> Vec<String> {
    match family {
        BiometricDistroFamily::Arch if which_exists("pacman") => {
            if let Some(set) = pacman_set {
                let mut found = Vec::new();
                for c in candidates {
                    if set.contains(*c) {
                        found.push((*c).to_string());
                    }
                }
                return found;
            }
        }
        BiometricDistroFamily::Fedora if which_exists("rpm") => {
            let mut found = Vec::new();
            for c in candidates {
                if Command::new("rpm")
                    .args(["-q", c])
                    .stdout(Stdio::null())
                    .stderr(Stdio::null())
                    .status()
                    .is_ok_and(|s| s.success())
                {
                    found.push((*c).to_string());
                }
            }
            return found;
        }
        BiometricDistroFamily::Debian if which_exists("dpkg-query") => {
            let mut found = Vec::new();
            for c in candidates {
                if let Ok(out) = Command::new("dpkg-query")
                    .args(["-W", "-f=${db:Status-Abbrev}", c])
                    .output()
                    && out.status.success()
                {
                    let status = String::from_utf8_lossy(&out.stdout);
                    if status.starts_with("ii") || status.starts_with("hi") {
                        found.push((*c).to_string());
                    }
                }
            }
            return found;
        }
        _ => {}
    }

    if cli_installed || pam_installed {
        vec![primary_pkg.to_string()]
    } else {
        Vec::new()
    }
}

fn fprint_candidates(family: &BiometricDistroFamily) -> &'static [&'static str] {
    match family {
        BiometricDistroFamily::Arch => &["fprintd", "fprintd-git"],
        BiometricDistroFamily::Fedora => &["fprintd", "fprintd-pam"],
        BiometricDistroFamily::Debian => &["fprintd", "libpam-fprintd"],
        BiometricDistroFamily::NixOS | BiometricDistroFamily::Unknown(_) => &["fprintd"],
    }
}

fn howdy_candidates() -> &'static [&'static str] {
    &["howdy", "howdy-git"]
}

fn check_pacman_sync_has(pkg: &str) -> bool {
    Command::new("pacman")
        .args(["-Si", pkg])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .is_ok_and(|s| s.success())
}

fn check_dnf_has(pkg: &str) -> bool {
    Command::new("dnf")
        .args(["info", "-q", pkg])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .is_ok_and(|s| s.success())
}

fn check_apt_has(pkg: &str) -> bool {
    Command::new("apt-cache")
        .args(["show", pkg])
        .output()
        .is_ok_and(|out| out.status.success() && !String::from_utf8_lossy(&out.stdout).trim().is_empty())
}

pub fn is_usb_fingerprint_descriptor(
    vid: &str,
    pid: &str,
    manufacturer: &str,
    product: &str,
) -> bool {
    let vid_l = vid.trim().to_ascii_lowercase();
    let pid_l = pid.trim().to_ascii_lowercase();
    let combined = format!("{} {}", manufacturer.trim(), product.trim()).to_ascii_lowercase();

    if [
        "fingerprint",
        "finger print",
        "biometric",
        "touchchip",
        "validity sensor",
        "wbdi",
        "egismoc",
        "egistec",
        "authentec",
        "upek",
        "match-on-chip",
    ]
    .iter()
    .any(|kw| combined.contains(kw))
    {
        return true;
    }

    let is_unrelated_peripheral = ["mouse", "keyboard", "camera", "webcam", "audio", "bluetooth"]
        .iter()
        .any(|kw| combined.contains(kw));
    if is_unrelated_peripheral {
        return false;
    }

    if matches!(
        vid_l.as_str(),
        "27c6" | "138a" | "1c7a" | "08ff" | "147e" | "2808"
    ) {
        return true;
    }

    if vid_l == "06cb" {
        return !["touchpad", "clickpad", "trackpad"]
            .iter()
            .any(|kw| combined.contains(kw));
    }

    if vid_l == "04f3" {
        return pid_l.starts_with("0c")
            || ["finger", "fp", "moc"].iter().any(|kw| combined.contains(kw));
    }

    false
}

fn probe_usb_fingerprint_sysfs() -> Option<String> {
    if Path::new("/sys/class/fingerprint").exists()
        && let Ok(entries) = fs::read_dir("/sys/class/fingerprint")
    {
        for entry in entries.flatten() {
            let name = entry.file_name().to_string_lossy().to_string();
            if !name.is_empty() {
                return Some(format!("/sys/class/fingerprint/{name}"));
            }
        }
    }

    let entries = fs::read_dir("/sys/bus/usb/devices").ok()?;
    for entry in entries.flatten() {
        let p = entry.path();
        let vid = fs::read_to_string(p.join("idVendor")).unwrap_or_default();
        if vid.trim().is_empty() {
            continue;
        }
        let pid = fs::read_to_string(p.join("idProduct")).unwrap_or_default();
        let mfg = fs::read_to_string(p.join("manufacturer")).unwrap_or_default();
        let prod = fs::read_to_string(p.join("product")).unwrap_or_default();
        if is_usb_fingerprint_descriptor(&vid, &pid, &mfg, &prod) {
            let label = format!("{} {}", mfg.trim(), prod.trim()).trim().to_string();
            return Some(if label.is_empty() {
                format!("USB {}:{}", vid.trim(), pid.trim())
            } else {
                label
            });
        }
    }
    None
}

pub fn parse_fprintd_list_output(raw: &str) -> (bool, Option<String>, usize) {
    let lower = raw.to_ascii_lowercase();
    if lower.contains("no devices available") || raw.trim().is_empty() {
        return (false, None, 0);
    }

    let mut hw = false;
    let mut device_label = None;
    let mut enrolled_count = 0usize;

    for line in raw.lines() {
        let trimmed = line.trim();
        let line_lower = trimmed.to_ascii_lowercase();
        if line_lower.contains("device at ")
            || line_lower.contains("using device ")
            || line_lower.starts_with("found ")
        {
            hw = true;
        }
        if let Some(rest) = trimmed.strip_prefix("Fingerprints for user ") {
            hw = true;
            if let Some((_, dev)) = rest.split_once(" on ") {
                let cleaned = dev.trim_end_matches(':').trim();
                if !cleaned.is_empty() {
                    device_label = Some(cleaned.to_string());
                }
            }
        }
        if let Some(finger) = trimmed.strip_prefix("- ")
            && !finger.trim().is_empty()
        {
            enrolled_count += 1;
        }
    }

    (hw, device_label, enrolled_count)
}

fn run_with_timeout_2s(bin: &str, args: &[&str]) -> Option<std::process::Output> {
    if which_exists("timeout") {
        let mut cmd = Command::new("timeout");
        cmd.arg("2").arg(bin).args(args);
        cmd.output().ok()
    } else {
        Command::new(bin).args(args).output().ok()
    }
}

fn probe_fprint_hardware_and_enrolled(cli_installed: bool) -> (bool, Option<String>, usize) {
    let usb_label = probe_usb_fingerprint_sysfs();
    let mut hw = usb_label.is_some();
    let mut label = usb_label;
    let mut enrolled_count = 0usize;

    if cli_installed {
        let user = current_username();
        if let Some(out) = run_with_timeout_2s("fprintd-list", &[user.as_str()]) {
            let combined = format!(
                "{}\n{}",
                String::from_utf8_lossy(&out.stdout),
                String::from_utf8_lossy(&out.stderr)
            );
            let (daemon_hw, daemon_label, count) = parse_fprintd_list_output(&combined);
            hw = hw || daemon_hw;
            if let Some(dl) = daemon_label {
                label = Some(dl);
            }
            enrolled_count = count;
        }
    }

    (hw, label, enrolled_count)
}

fn collect_video_devices_in(dev_dir: &Path, sys_v4l_dir: &Path) -> Vec<(String, String)> {
    let mut entries: Vec<String> = fs::read_dir(dev_dir)
        .ok()
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|e| {
            let name = e.file_name().to_string_lossy().to_string();
            let suffix = name.strip_prefix("video")?;
            if !suffix.is_empty() && suffix.chars().all(|c| c.is_ascii_digit()) {
                Some(name)
            } else {
                None
            }
        })
        .collect();
    entries.sort();

    entries
        .into_iter()
        .map(|node| {
            let dev_path = dev_dir.join(&node).to_string_lossy().to_string();
            let sys_name = fs::read_to_string(sys_v4l_dir.join(&node).join("name"))
                .ok()
                .map(|s| s.trim().to_string())
                .filter(|s| !s.is_empty());
            let label = match sys_name {
                Some(n) => format!("{dev_path} ({n})"),
                None => dev_path,
            };
            (node, label)
        })
        .collect()
}

pub fn parse_howdy_dat_content(raw: &str) -> usize {
    let trimmed = raw.trim();
    if trimmed.is_empty() || trimmed == "[]" {
        return 0;
    }
    if let Ok(JsonValue::Array(items)) = parse_json(trimmed) {
        return items.len();
    }
    // Algunas versiones antiguas de Howdy guardan objetos JSON línea por línea.
    let mut line_objects = 0usize;
    for line in trimmed.lines() {
        let lt = line.trim();
        if lt.is_empty() {
            continue;
        }
        if matches!(parse_json(lt), Ok(JsonValue::Object(_))) {
            line_objects += 1;
        }
    }
    line_objects
}

pub fn parse_howdy_list_output(raw: &str) -> usize {
    let lower = raw.to_ascii_lowercase();
    if lower.contains("no face models") || lower.contains("no known faces") {
        return 0;
    }
    let mut count = 0usize;
    for line in raw.lines() {
        let trimmed = line.trim();
        let Some(first_tok) = trimmed.split_whitespace().next() else {
            continue;
        };
        if !first_tok.is_empty() && first_tok.chars().all(|c| c.is_ascii_digit()) {
            count += 1;
        }
    }
    count
}

fn probe_howdy_hardware_and_enrolled(cli_installed: bool) -> (bool, Option<String>, usize) {
    let devs = collect_video_devices_in(Path::new("/dev"), Path::new("/sys/class/video4linux"));
    let hw = !devs.is_empty();
    let label = devs
        .iter()
        .find(|(_, lbl)| {
            let l = lbl.to_ascii_lowercase();
            l.contains(" ir") || l.contains("infrared")
        })
        .or_else(|| devs.first())
        .map(|(_, lbl)| lbl.clone());

    let user = current_username();
    let model_paths = [
        PathBuf::from(format!("/etc/howdy/models/{user}.dat")),
        PathBuf::from(format!("/var/lib/howdy/models/{user}.dat")),
        PathBuf::from(format!("/usr/lib/security/howdy/models/{user}.dat")),
        PathBuf::from(format!("/lib/security/howdy/models/{user}.dat")),
    ];

    let mut enrolled_count = 0usize;
    let mut saw_unreadable_nonempty_dat = false;
    for p in &model_paths {
        match fs::read_to_string(p) {
            Ok(raw) => {
                let c = parse_howdy_dat_content(&raw);
                if c > 0 {
                    enrolled_count = c;
                    break;
                }
            }
            Err(e) if e.kind() == std::io::ErrorKind::PermissionDenied => {
                if let Ok(meta) = fs::metadata(p)
                    && meta.len() > 4
                {
                    saw_unreadable_nonempty_dat = true;
                }
            }
            Err(_) => {}
        }
    }

    if enrolled_count == 0 && cli_installed {
        if let Some(out) = run_with_timeout_2s("howdy", &["-U", user.as_str(), "list"])
            && out.status.success()
        {
            enrolled_count = parse_howdy_list_output(&String::from_utf8_lossy(&out.stdout));
        }
        if enrolled_count == 0 && saw_unreadable_nonempty_dat {
            enrolled_count = 1;
        }
    }

    (hw, label, enrolled_count)
}

fn read_enabled_in_conf(root: &Path, kind: BiometricKind) -> bool {
    theme::get_schema_key(root, kind.config_key())
        .map(|(_, resolved)| resolved.value == "true")
        .unwrap_or(false)
}

fn determine_install_method(
    kind: BiometricKind,
    family: &BiometricDistroFamily,
    aur_helper: Option<&str>,
    pacman_has_howdy: bool,
) -> String {
    match (kind, family) {
        (BiometricKind::Fprint, BiometricDistroFamily::Arch) => "pacman".to_string(),
        (BiometricKind::Fprint, BiometricDistroFamily::Fedora) => "dnf".to_string(),
        (BiometricKind::Fprint, BiometricDistroFamily::Debian) => "apt".to_string(),
        (BiometricKind::Howdy, BiometricDistroFamily::Arch) => {
            if pacman_has_howdy {
                "pacman".to_string()
            } else if aur_helper.is_some() {
                "aur-terminal".to_string()
            } else {
                "aur-missing-helper".to_string()
            }
        }
        (BiometricKind::Howdy, BiometricDistroFamily::Fedora) => "dnf".to_string(),
        (BiometricKind::Howdy, BiometricDistroFamily::Debian) => "apt".to_string(),
        (_, BiometricDistroFamily::NixOS) => "nixos".to_string(),
        (_, BiometricDistroFamily::Unknown(_)) => "unsupported".to_string(),
    }
}

pub fn probe_status_report(root: &Path) -> BiometricStatusReport {
    let sys = detect_system();
    let family = detect_biometric_distro(&sys);
    let terminal = detect_interactive_terminal();
    let pacman_set = if matches!(family, BiometricDistroFamily::Arch) && which_exists("pacman") {
        query_pacman_installed_set()
    } else {
        None
    };

    let fp_cli = which_exists(BiometricKind::Fprint.cli_bin());
    let fp_pam = has_pam_module(BiometricKind::Fprint.pam_lib_name());
    let fp_installed_list = query_installed_package(
        &family,
        pacman_set.as_ref(),
        fprint_candidates(&family),
        fp_cli,
        fp_pam,
        BiometricKind::Fprint.primary_pkg_name(),
    );
    let fp_pkg_installed = !fp_installed_list.is_empty();
    let (fp_hw, fp_hw_label, fp_enrolled) = probe_fprint_hardware_and_enrolled(fp_cli);
    let fp_conf = read_enabled_in_conf(root, BiometricKind::Fprint);
    let fp_method = determine_install_method(
        BiometricKind::Fprint,
        &family,
        sys.aur_helper.as_deref(),
        false,
    );

    let hw_cli = which_exists(BiometricKind::Howdy.cli_bin());
    let hw_pam = has_pam_module(BiometricKind::Howdy.pam_lib_name());
    let hw_installed_list = query_installed_package(
        &family,
        pacman_set.as_ref(),
        howdy_candidates(),
        hw_cli,
        hw_pam,
        BiometricKind::Howdy.primary_pkg_name(),
    );
    let hw_pkg_installed = !hw_installed_list.is_empty();
    let pacman_has_howdy = !hw_pkg_installed
        && matches!(family, BiometricDistroFamily::Arch)
        && which_exists("pacman")
        && check_pacman_sync_has("howdy");
    let (hw_hw, hw_hw_label, hw_enrolled) = probe_howdy_hardware_and_enrolled(hw_cli);
    let hw_conf = read_enabled_in_conf(root, BiometricKind::Howdy);
    let hw_method = determine_install_method(
        BiometricKind::Howdy,
        &family,
        sys.aur_helper.as_deref(),
        pacman_has_howdy,
    );

    BiometricStatusReport {
        distro_id: sys.distro_id.clone(),
        distro_family: family.clone(),
        aur_helper: sys.aur_helper.clone(),
        terminal,
        fprint: BiometricKindStatus {
            kind: BiometricKind::Fprint,
            pkg_name: BiometricKind::Fprint.primary_pkg_name().to_string(),
            installed_pkg_name: fp_installed_list.first().cloned(),
            pkg_installed: fp_pkg_installed,
            cli_installed: fp_cli,
            pam_module_installed: fp_pam,
            hardware_available: fp_hw,
            hardware_label: fp_hw_label,
            enrolled: fp_enrolled > 0,
            enrolled_count: fp_enrolled,
            enabled_in_conf: fp_conf,
            ready: fp_pkg_installed && fp_cli && fp_hw && fp_enrolled > 0,
            install_method: fp_method,
            distro_family: family.clone(),
            distro_id: sys.distro_id.clone(),
            aur_helper: sys.aur_helper.clone(),
        },
        howdy: BiometricKindStatus {
            kind: BiometricKind::Howdy,
            pkg_name: BiometricKind::Howdy.primary_pkg_name().to_string(),
            installed_pkg_name: hw_installed_list.first().cloned(),
            pkg_installed: hw_pkg_installed,
            cli_installed: hw_cli,
            pam_module_installed: hw_pam,
            hardware_available: hw_hw,
            hardware_label: hw_hw_label,
            enrolled: hw_enrolled > 0,
            enrolled_count: hw_enrolled,
            enabled_in_conf: hw_conf,
            ready: hw_pkg_installed && hw_cli && hw_hw && hw_enrolled > 0,
            install_method: hw_method,
            distro_family: family,
            distro_id: sys.distro_id,
            aur_helper: sys.aur_helper,
        },
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EnablePlan {
    pub install_method: String,
    pub command: CommandSpec,
}

#[derive(Debug, Clone)]
pub struct EnableContext<'a> {
    pub kind: BiometricKind,
    pub family: &'a BiometricDistroFamily,
    pub aur_helper: Option<&'a str>,
    pub terminal: Option<&'a str>,
    pub pacman_has_howdy: bool,
    pub dnf_has_howdy: bool,
    pub apt_has_howdy: bool,
}

pub fn plan_enable_install(ctx: &EnableContext<'_>) -> Result<EnablePlan, String> {
    match (ctx.kind, ctx.family) {
        (BiometricKind::Fprint, BiometricDistroFamily::Arch) => {
            let script = "pacman -S --needed --noconfirm fprintd && (systemctl enable fprintd.service >/dev/null 2>&1 || true)";
            Ok(EnablePlan {
                install_method: "pacman".to_string(),
                command: CommandSpec::new(
                    "pkexec",
                    vec!["bash".to_string(), "-lc".to_string(), script.to_string()],
                ),
            })
        }
        (BiometricKind::Fprint, BiometricDistroFamily::Fedora) => Ok(EnablePlan {
            install_method: "dnf".to_string(),
            command: CommandSpec::new(
                "pkexec",
                vec![
                    "dnf".to_string(),
                    "install".to_string(),
                    "-y".to_string(),
                    "fprintd".to_string(),
                    "fprintd-pam".to_string(),
                ],
            ),
        }),
        (BiometricKind::Fprint, BiometricDistroFamily::Debian) => Ok(EnablePlan {
            install_method: "apt".to_string(),
            command: CommandSpec::new(
                "pkexec",
                vec![
                    "apt-get".to_string(),
                    "install".to_string(),
                    "-y".to_string(),
                    "fprintd".to_string(),
                    "libpam-fprintd".to_string(),
                ],
            ),
        }),
        (BiometricKind::Howdy, BiometricDistroFamily::Arch) => {
            if ctx.pacman_has_howdy {
                Ok(EnablePlan {
                    install_method: "pacman".to_string(),
                    command: CommandSpec::new(
                        "pkexec",
                        vec![
                            "pacman".to_string(),
                            "-S".to_string(),
                            "--needed".to_string(),
                            "--noconfirm".to_string(),
                            "howdy".to_string(),
                        ],
                    ),
                })
            } else {
                let Some(helper) = ctx.aur_helper else {
                    return Err(
                        "No se encontró 'howdy' en repositorios pacman ni un helper AUR (paru/yay). Instala paru o yay primero."
                            .to_string(),
                    );
                };
                let Some(term) = ctx.terminal else {
                    return Err(
                        "Se requiere kitty, foot o alacritty para instalar 'howdy' desde AUR de forma interactiva."
                            .to_string(),
                    );
                };
                let script = format!(
                    "{helper} -S --needed howdy; rc=$?; echo; \
if [ \"$rc\" -eq 0 ]; then echo 'Howdy instalado correctamente.'; \
else echo \"Instalación de Howdy finalizada con error (código $rc).\"; fi; \
read -r -p 'Presiona Enter para cerrar...' _; exit \"$rc\""
                );
                Ok(EnablePlan {
                    install_method: "aur-terminal".to_string(),
                    command: wrap_in_terminal_cmd(term, "Nimbo · Instalar Howdy", &script),
                })
            }
        }
        (BiometricKind::Howdy, BiometricDistroFamily::Fedora) => {
            if !ctx.dnf_has_howdy {
                return Err(
                    "El paquete 'howdy' no está disponible en los repositorios DNF/COPR configurados en Fedora. Habilita un repositorio COPR de Howdy e inténtalo de nuevo."
                        .to_string(),
                );
            }
            Ok(EnablePlan {
                install_method: "dnf".to_string(),
                command: CommandSpec::new(
                    "pkexec",
                    vec![
                        "dnf".to_string(),
                        "install".to_string(),
                        "-y".to_string(),
                        "howdy".to_string(),
                    ],
                ),
            })
        }
        (BiometricKind::Howdy, BiometricDistroFamily::Debian) => {
            if !ctx.apt_has_howdy {
                return Err(
                    "El paquete 'howdy' no se encontró en APT (apt-cache show howdy). Añade el PPA o repositorio de Howdy en Ubuntu/Debian primero."
                        .to_string(),
                );
            }
            Ok(EnablePlan {
                install_method: "apt".to_string(),
                command: CommandSpec::new(
                    "pkexec",
                    vec![
                        "apt-get".to_string(),
                        "install".to_string(),
                        "-y".to_string(),
                        "howdy".to_string(),
                    ],
                ),
            })
        }
        (kind, BiometricDistroFamily::NixOS) => Err(format!(
            "NixOS requiere configuración declarativa: añade `{}` a tu sistema Nix y reconstruye antes de activar.",
            kind.nix_hint()
        )),
        (_, BiometricDistroFamily::Unknown(id)) => Err(format!(
            "Distribución '{id}' sin soporte automático de instalación para paquetes biométricos."
        )),
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum DisablePlan {
    NoPackageChange { note: String },
    RunUninstall { command: CommandSpec },
}

pub fn plan_disable_uninstall(
    kind: BiometricKind,
    family: &BiometricDistroFamily,
    installed_pkgs: &[String],
    keep_pkg: bool,
) -> DisablePlan {
    if keep_pkg {
        return DisablePlan::NoPackageChange {
            note: "Desactivado en configuración (--keep-pkg: paquete conservado).".to_string(),
        };
    }
    if installed_pkgs.is_empty() {
        return DisablePlan::NoPackageChange {
            note: "Desactivado en configuración (el paquete no estaba instalado).".to_string(),
        };
    }

    match family {
        BiometricDistroFamily::Arch => {
            let pkg_list = installed_pkgs.join(" ");
            let script =
                format!("pacman -Rns --noconfirm {pkg_list} || pacman -R --noconfirm {pkg_list}");
            DisablePlan::RunUninstall {
                command: CommandSpec::new(
                    "pkexec",
                    vec!["bash".to_string(), "-lc".to_string(), script],
                ),
            }
        }
        BiometricDistroFamily::Fedora => {
            let mut args = vec!["dnf".to_string(), "remove".to_string(), "-y".to_string()];
            args.extend(installed_pkgs.iter().cloned());
            DisablePlan::RunUninstall {
                command: CommandSpec::new("pkexec", args),
            }
        }
        BiometricDistroFamily::Debian => {
            let mut args = vec![
                "apt-get".to_string(),
                "remove".to_string(),
                "-y".to_string(),
            ];
            args.extend(installed_pkgs.iter().cloned());
            DisablePlan::RunUninstall {
                command: CommandSpec::new("pkexec", args),
            }
        }
        BiometricDistroFamily::NixOS => DisablePlan::NoPackageChange {
            note: format!(
                "Desactivado en nimbo.conf. En NixOS el paquete es declarativo (retira `{}` de tu configuración Nix).",
                kind.nix_hint()
            ),
        },
        BiometricDistroFamily::Unknown(id) => DisablePlan::NoPackageChange {
            note: format!(
                "Desactivado en nimbo.conf; desinstalación automática no soportada para distro '{id}'."
            ),
        },
    }
}

pub fn plan_enroll_command(
    kind: BiometricKind,
    terminal: Option<&str>,
) -> Result<CommandSpec, String> {
    let Some(term) = terminal else {
        return Err(
            "No se encontró terminal interactiva (kitty, foot o alacritty) para ejecutar el registro."
                .to_string(),
        );
    };
    let (title, script) = match kind {
        BiometricKind::Fprint => (
            "Nimbo · Registrar Huella",
            "fprintd-enroll; rc=$?; echo; \
if [ \"$rc\" -eq 0 ]; then echo 'Huella registrada correctamente.'; fprintd-list \"${USER:-$(id -un)}\" 2>/dev/null || true; \
else echo \"Error registrando huella (código $rc).\"; fi; \
read -r -p 'Presiona Enter para cerrar...' _; exit \"$rc\"",
        ),
        BiometricKind::Howdy => (
            "Nimbo · Registrar Rostro IR",
            "sudo howdy add; rc=$?; echo; \
if [ \"$rc\" -eq 0 ]; then echo 'Rostro IR registrado correctamente en Howdy.'; \
else echo \"Error registrando rostro en Howdy (código $rc).\"; fi; \
read -r -p 'Presiona Enter para cerrar...' _; exit \"$rc\"",
        ),
    };
    Ok(wrap_in_terminal_cmd(term, title, script))
}

fn execute_command_spec(spec: &CommandSpec) -> Result<bool, String> {
    Command::new(&spec.program)
        .args(&spec.args)
        .status()
        .map(|s| s.success())
        .map_err(|e| format!("Error ejecutando '{}': {e}", spec.program))
}

pub fn run_enable(
    root: &Path,
    kind: BiometricKind,
    dry_run: bool,
    no_reload: bool,
) -> BiometricActionOutcome {
    let report = probe_status_report(root);
    let st = report.by_kind(kind).clone();

    if st.pkg_installed {
        if dry_run {
            return BiometricActionOutcome::from_status(
                "enable",
                &st,
                true,
                true,
                format!(
                    "[dry-run] '{}' ya está instalado; se establecería {} = true.",
                    st.pkg_name,
                    kind.config_key()
                ),
            );
        }

        return match theme::set_config_key_opts(root, kind.config_key(), "true", !no_reload) {
            Ok(_) => {
                let updated = probe_status_report(root).by_kind(kind).clone();
                BiometricActionOutcome::from_status(
                    "enable",
                    &updated,
                    true,
                    false,
                    format!("{} activado (paquete ya instalado).", kind.label()),
                )
            }
            Err(e) => BiometricActionOutcome::from_status("enable", &st, false, false, e),
        };
    }

    let pacman_has_howdy = kind == BiometricKind::Howdy
        && matches!(st.distro_family, BiometricDistroFamily::Arch)
        && which_exists("pacman")
        && check_pacman_sync_has("howdy");
    let dnf_has_howdy = kind == BiometricKind::Howdy
        && matches!(st.distro_family, BiometricDistroFamily::Fedora)
        && check_dnf_has("howdy");
    let apt_has_howdy = kind == BiometricKind::Howdy
        && matches!(st.distro_family, BiometricDistroFamily::Debian)
        && check_apt_has("howdy");

    let ctx = EnableContext {
        kind,
        family: &st.distro_family,
        aur_helper: st.aur_helper.as_deref(),
        terminal: report.terminal.as_deref(),
        pacman_has_howdy,
        dnf_has_howdy,
        apt_has_howdy,
    };

    let plan = match plan_enable_install(&ctx) {
        Ok(p) => p,
        Err(msg) => return BiometricActionOutcome::from_status("enable", &st, false, dry_run, msg),
    };

    let cmd_str = plan.command.display_line();
    if dry_run {
        let mut out = BiometricActionOutcome::from_status(
            "enable",
            &st,
            true,
            true,
            format!(
                "[dry-run] Plan listo para instalar y activar {}.",
                kind.label()
            ),
        );
        out.install_method = plan.install_method;
        out.commands = vec![cmd_str];
        return out;
    }

    match execute_command_spec(&plan.command) {
        Ok(true) => {}
        Ok(false) => {
            let mut out = BiometricActionOutcome::from_status(
                "enable",
                &st,
                false,
                false,
                format!(
                    "Instalación de '{}' cancelada o fallida. No se modificó nimbo.conf.",
                    st.pkg_name
                ),
            );
            out.install_method = plan.install_method;
            out.commands = vec![cmd_str];
            return out;
        }
        Err(e) => {
            let mut out = BiometricActionOutcome::from_status("enable", &st, false, false, e);
            out.install_method = plan.install_method;
            out.commands = vec![cmd_str];
            return out;
        }
    }

    let after_install = probe_status_report(root).by_kind(kind).clone();
    if !after_install.pkg_installed {
        let mut out = BiometricActionOutcome::from_status(
            "enable",
            &after_install,
            false,
            false,
            format!(
                "El comando terminó pero '{}' sigue sin figurar instalado. No se activó en nimbo.conf.",
                after_install.pkg_name
            ),
        );
        out.install_method = plan.install_method;
        out.commands = vec![cmd_str];
        return out;
    }

    if let Err(e) = theme::set_config_key_opts(root, kind.config_key(), "true", !no_reload) {
        let mut out = BiometricActionOutcome::from_status(
            "enable",
            &after_install,
            false,
            false,
            format!("Paquete instalado, pero falló guardar nimbo.conf: {e}"),
        );
        out.pkg_changed = true;
        out.install_method = plan.install_method;
        out.commands = vec![cmd_str];
        return out;
    }

    let final_st = probe_status_report(root).by_kind(kind).clone();
    let mut out = BiometricActionOutcome::from_status(
        "enable",
        &final_st,
        true,
        false,
        format!("{} instalado y activado.", kind.label()),
    );
    out.pkg_changed = true;
    out.install_method = plan.install_method;
    out.commands = vec![cmd_str];
    out
}

fn installed_pkgs_for_uninstall(kind: BiometricKind, st: &BiometricKindStatus) -> Vec<String> {
    if !st.pkg_installed {
        return Vec::new();
    }
    let candidates = match kind {
        BiometricKind::Fprint => fprint_candidates(&st.distro_family),
        BiometricKind::Howdy => howdy_candidates(),
    };
    let pacman_set =
        if matches!(st.distro_family, BiometricDistroFamily::Arch) && which_exists("pacman") {
            query_pacman_installed_set()
        } else {
            None
        };
    let pkgs = query_installed_package(
        &st.distro_family,
        pacman_set.as_ref(),
        candidates,
        st.cli_installed,
        st.pam_module_installed,
        kind.primary_pkg_name(),
    );
    if pkgs.is_empty() {
        vec![
            st.installed_pkg_name
                .clone()
                .unwrap_or_else(|| kind.primary_pkg_name().to_string()),
        ]
    } else {
        pkgs
    }
}

#[derive(Debug, Clone, Copy)]
struct DisableExecOpts {
    kind: BiometricKind,
    dry_run: bool,
    no_reload: bool,
}

fn finish_disable_with_plan(
    root: &Path,
    st: &BiometricKindStatus,
    plan: DisablePlan,
    opts: DisableExecOpts,
    run_cmd: impl FnOnce(&CommandSpec) -> Result<bool, String>,
    reprobe_pkg: impl FnOnce() -> bool,
) -> BiometricActionOutcome {
    let cmds = match &plan {
        DisablePlan::RunUninstall { command } => vec![command.display_line()],
        DisablePlan::NoPackageChange { .. } => Vec::new(),
    };

    if opts.dry_run {
        let msg = match &plan {
            DisablePlan::RunUninstall { .. } => format!(
                "[dry-run] Plan listo para desactivar {} y desinstalar paquete.",
                opts.kind.label()
            ),
            DisablePlan::NoPackageChange { note } => format!("[dry-run] {note}"),
        };
        let mut out = BiometricActionOutcome::from_status("disable", st, true, true, msg);
        out.commands = cmds;
        return out;
    }

    if let Err(e) = theme::set_config_key_opts(root, opts.kind.config_key(), "false", false) {
        let mut out = BiometricActionOutcome::from_status("disable", st, false, false, e);
        out.commands = cmds;
        return out;
    }

    match plan {
        DisablePlan::NoPackageChange { note } => {
            #[cfg(not(test))]
            if !opts.no_reload {
                theme::notify_quickshell_reload(root);
            }
            #[cfg(test)]
            let _ = opts.no_reload;
            let mut out = BiometricActionOutcome::from_status("disable", st, true, false, note);
            out.enabled_in_conf = false;
            out
        }
        DisablePlan::RunUninstall { command } => {
            let cmd_res = run_cmd(&command);
            #[cfg(not(test))]
            if !opts.no_reload {
                theme::notify_quickshell_reload(root);
            }
            #[cfg(test)]
            let _ = opts.no_reload;

            let still_installed = match &cmd_res {
                Ok(true) => reprobe_pkg(),
                _ => true,
            };

            match cmd_res {
                Ok(true) if !still_installed => {
                    let mut out = BiometricActionOutcome::from_status(
                        "disable",
                        st,
                        true,
                        false,
                        format!("{} desactivado y paquete desinstalado.", opts.kind.label()),
                    );
                    out.enabled_in_conf = false;
                    out.pkg_installed = false;
                    out.pkg_changed = true;
                    out.pkg_removed = true;
                    out.cli_installed = false;
                    out.enrolled = false;
                    out.enrolled_count = 0;
                    out.commands = cmds;
                    out
                }
                Ok(_) => {
                    let mut out = BiometricActionOutcome::from_status(
                        "disable",
                        st,
                        false,
                        false,
                        format!(
                            "Desactivado en nimbo.conf, pero la desinstalación de '{}' fue cancelada o falló.",
                            st.pkg_name
                        ),
                    );
                    out.enabled_in_conf = false;
                    out.pkg_installed = true;
                    out.commands = cmds;
                    out
                }
                Err(e) => {
                    let mut out = BiometricActionOutcome::from_status(
                        "disable",
                        st,
                        false,
                        false,
                        format!("Desactivado en nimbo.conf, pero falló desinstalar: {e}"),
                    );
                    out.enabled_in_conf = false;
                    out.pkg_installed = true;
                    out.commands = cmds;
                    out
                }
            }
        }
    }
}

pub fn run_disable(
    root: &Path,
    kind: BiometricKind,
    keep_pkg: bool,
    dry_run: bool,
    no_reload: bool,
) -> BiometricActionOutcome {
    let report = probe_status_report(root);
    let st = report.by_kind(kind).clone();
    let pkgs = installed_pkgs_for_uninstall(kind, &st);
    let plan = plan_disable_uninstall(kind, &st.distro_family, &pkgs, keep_pkg);

    let mut outcome = finish_disable_with_plan(
        root,
        &st,
        plan,
        DisableExecOpts {
            kind,
            dry_run,
            no_reload,
        },
        execute_command_spec,
        || probe_status_report(root).by_kind(kind).pkg_installed,
    );

    if !dry_run && outcome.pkg_removed {
        let final_st = probe_status_report(root).by_kind(kind).clone();
        outcome.cli_installed = final_st.cli_installed;
        outcome.hardware_available = final_st.hardware_available;
        outcome.enrolled = final_st.enrolled;
        outcome.enrolled_count = final_st.enrolled_count;
    }
    outcome
}

pub fn run_enroll(root: &Path, kind: BiometricKind, dry_run: bool) -> BiometricActionOutcome {
    let report = probe_status_report(root);
    let st = report.by_kind(kind).clone();

    if !dry_run && !st.cli_installed {
        return BiometricActionOutcome::from_status(
            "enroll",
            &st,
            false,
            false,
            format!(
                "No está instalado '{}'. Activa primero {} para instalar el paquete antes de registrar.",
                kind.cli_bin(),
                kind.label()
            ),
        );
    }

    let term = report
        .terminal
        .as_deref()
        .or(if dry_run { Some("kitty") } else { None });
    let cmd = match plan_enroll_command(kind, term) {
        Ok(c) => c,
        Err(msg) => return BiometricActionOutcome::from_status("enroll", &st, false, dry_run, msg),
    };

    let cmd_str = cmd.display_line();
    if dry_run {
        let mut out = BiometricActionOutcome::from_status(
            "enroll",
            &st,
            true,
            true,
            format!(
                "[dry-run] Terminal flotante lista para registrar {}.",
                kind.label()
            ),
        );
        out.commands = vec![cmd_str];
        return out;
    }

    let exec_ok = match execute_command_spec(&cmd) {
        Ok(ok) => ok,
        Err(e) => {
            let mut out = BiometricActionOutcome::from_status("enroll", &st, false, false, e);
            out.commands = vec![cmd_str];
            return out;
        }
    };

    let after = probe_status_report(root).by_kind(kind).clone();
    let msg = if exec_ok {
        format!(
            "Registro finalizado ({} registrados).",
            after.enrolled_count
        )
    } else {
        "Registro cancelado o sin cambios.".to_string()
    };
    let mut out = BiometricActionOutcome::from_status("enroll", &after, exec_ok, false, msg);
    out.commands = vec![cmd_str];
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn make_temp_root(tag: &str, fprint_val: bool, howdy_val: bool) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let root = env::temp_dir().join(format!("nimbo-bio-{tag}-{}-{nanos}", std::process::id()));
        let nimbo_dir = root.join("dots/nimbo");
        fs::create_dir_all(&nimbo_dir).unwrap();
        let conf = format!(
            "power {{\n    profile = balanced\n    idle_lock_timeout_sec = 300\n    biometric_fprint = {fprint_val}\n    biometric_howdy = {howdy_val}\n}}\n"
        );
        fs::write(nimbo_dir.join("defaults.conf"), &conf).unwrap();
        fs::write(nimbo_dir.join("nimbo.conf"), &conf).unwrap();
        root
    }

    fn fake_status(kind: BiometricKind, family: BiometricDistroFamily) -> BiometricKindStatus {
        BiometricKindStatus {
            kind,
            pkg_name: kind.primary_pkg_name().to_string(),
            installed_pkg_name: Some(kind.primary_pkg_name().to_string()),
            pkg_installed: true,
            cli_installed: true,
            pam_module_installed: true,
            hardware_available: true,
            hardware_label: None,
            enrolled: false,
            enrolled_count: 0,
            enabled_in_conf: true,
            ready: false,
            install_method: "pacman".to_string(),
            distro_family: family,
            distro_id: "cachyos".to_string(),
            aur_helper: Some("paru".to_string()),
        }
    }

    #[test]
    fn test_distro_resolution_covers_arch_fedora_debian_nixos() {
        assert_eq!(
            resolve_distro_family_from(
                &DistroFamily::Arch,
                "cachyos",
                "arch",
                true,
                false,
                false,
                false
            ),
            BiometricDistroFamily::Arch
        );
        assert_eq!(
            resolve_distro_family_from(
                &DistroFamily::Fedora,
                "fedora",
                "",
                false,
                true,
                false,
                false
            ),
            BiometricDistroFamily::Fedora
        );
        assert_eq!(
            resolve_distro_family_from(
                &DistroFamily::Unknown("ubuntu".into()),
                "ubuntu",
                "debian",
                false,
                false,
                true,
                false
            ),
            BiometricDistroFamily::Debian
        );
        assert_eq!(
            resolve_distro_family_from(
                &DistroFamily::Unknown("mystery".into()),
                "mystery",
                "",
                false,
                false,
                true,
                false
            ),
            BiometricDistroFamily::Debian
        );
        assert_eq!(
            resolve_distro_family_from(
                &DistroFamily::NixOS,
                "nixos",
                "",
                false,
                false,
                false,
                true
            ),
            BiometricDistroFamily::NixOS
        );
    }

    #[test]
    fn test_hardware_and_enrollment_parsers() {
        let none = parse_fprintd_list_output("No devices available\n");
        assert_eq!(none, (false, None, 0));

        let two = parse_fprintd_list_output(
            "found 1 devices\nDevice at /net/reactivated/Fprint/Device/0\nUsing device /net/reactivated/Fprint/Device/0\nFingerprints for user alice on Goodix MOC Fingerprint:\n - right-index-finger\n - left-index-finger\n",
        );
        assert_eq!(
            two,
            (true, Some("Goodix MOC Fingerprint".to_string()), 2)
        );

        assert_eq!(parse_howdy_dat_content("[]"), 0);
        assert_eq!(
            parse_howdy_dat_content("[{\"id\":0,\"label\":\"Principal\"},{\"id\":1,\"label\":\"Oscuro\"}]"),
            2
        );
        assert_eq!(
            parse_howdy_list_output("Known face models for alice:\n  ID  Date                 Label\n  0   2026-01-01 10:00:00  Default\n"),
            1
        );

        assert!(!is_usb_fingerprint_descriptor(
            "30c9",
            "0069",
            "Luxvisions Innotech Limited",
            "HP Wide Vision HD Camera"
        ));
        assert!(!is_usb_fingerprint_descriptor(
            "046d",
            "c52b",
            "Logitech",
            "Unifying Receiver"
        ));
        assert!(is_usb_fingerprint_descriptor(
            "27c6",
            "63ac",
            "Shenzhen Goodix Technology Co.",
            "Goodix FingerPrint Device"
        ));
        assert!(is_usb_fingerprint_descriptor(
            "04f3",
            "0c4b",
            "ELAN",
            "ELAN:Fingerprint"
        ));
    }

    #[test]
    fn test_enable_plans_across_distros_and_error_cases() {
        let arch_fp = plan_enable_install(&EnableContext {
            kind: BiometricKind::Fprint,
            family: &BiometricDistroFamily::Arch,
            aur_helper: Some("paru"),
            terminal: Some("kitty"),
            pacman_has_howdy: false,
            dnf_has_howdy: false,
            apt_has_howdy: false,
        })
        .unwrap();
        assert_eq!(arch_fp.install_method, "pacman");
        assert_eq!(arch_fp.command.program, "pkexec");
        assert!(
            arch_fp
                .command
                .display_line()
                .contains("pacman -S --needed --noconfirm fprintd")
        );

        let arch_howdy_aur = plan_enable_install(&EnableContext {
            kind: BiometricKind::Howdy,
            family: &BiometricDistroFamily::Arch,
            aur_helper: Some("paru"),
            terminal: Some("kitty"),
            pacman_has_howdy: false,
            dnf_has_howdy: false,
            apt_has_howdy: false,
        })
        .unwrap();
        assert_eq!(arch_howdy_aur.install_method, "aur-terminal");
        assert_eq!(arch_howdy_aur.command.program, "kitty");
        assert!(
            arch_howdy_aur
                .command
                .args
                .contains(&BIOMETRIC_SETUP_CLASS.to_string())
        );
        assert!(
            arch_howdy_aur
                .command
                .display_line()
                .contains("paru -S --needed howdy")
        );

        let arch_howdy_repo = plan_enable_install(&EnableContext {
            kind: BiometricKind::Howdy,
            family: &BiometricDistroFamily::Arch,
            aur_helper: Some("paru"),
            terminal: Some("kitty"),
            pacman_has_howdy: true,
            dnf_has_howdy: false,
            apt_has_howdy: false,
        })
        .unwrap();
        assert_eq!(arch_howdy_repo.install_method, "pacman");
        assert_eq!(arch_howdy_repo.command.program, "pkexec");

        assert!(
            plan_enable_install(&EnableContext {
                kind: BiometricKind::Howdy,
                family: &BiometricDistroFamily::Arch,
                aur_helper: None,
                terminal: Some("kitty"),
                pacman_has_howdy: false,
                dnf_has_howdy: false,
                apt_has_howdy: false,
            })
            .is_err()
        );

        let fedora_fp = plan_enable_install(&EnableContext {
            kind: BiometricKind::Fprint,
            family: &BiometricDistroFamily::Fedora,
            aur_helper: None,
            terminal: None,
            pacman_has_howdy: false,
            dnf_has_howdy: false,
            apt_has_howdy: false,
        })
        .unwrap();
        assert_eq!(
            fedora_fp.command.display_line(),
            "pkexec dnf install -y fprintd fprintd-pam"
        );
        assert!(
            plan_enable_install(&EnableContext {
                kind: BiometricKind::Howdy,
                family: &BiometricDistroFamily::Fedora,
                aur_helper: None,
                terminal: None,
                pacman_has_howdy: false,
                dnf_has_howdy: false,
                apt_has_howdy: false,
            })
            .is_err()
        );

        let debian_fp = plan_enable_install(&EnableContext {
            kind: BiometricKind::Fprint,
            family: &BiometricDistroFamily::Debian,
            aur_helper: None,
            terminal: None,
            pacman_has_howdy: false,
            dnf_has_howdy: false,
            apt_has_howdy: false,
        })
        .unwrap();
        assert_eq!(
            debian_fp.command.display_line(),
            "pkexec apt-get install -y fprintd libpam-fprintd"
        );
        assert!(
            plan_enable_install(&EnableContext {
                kind: BiometricKind::Howdy,
                family: &BiometricDistroFamily::Debian,
                aur_helper: None,
                terminal: None,
                pacman_has_howdy: false,
                dnf_has_howdy: false,
                apt_has_howdy: false,
            })
            .is_err()
        );

        let nix_err = plan_enable_install(&EnableContext {
            kind: BiometricKind::Fprint,
            family: &BiometricDistroFamily::NixOS,
            aur_helper: None,
            terminal: None,
            pacman_has_howdy: false,
            dnf_has_howdy: false,
            apt_has_howdy: false,
        })
        .unwrap_err();
        assert!(nix_err.contains("services.fprintd.enable = true;"));
    }

    #[test]
    fn test_disable_plans_and_partial_failure_semantics() {
        let arch_uninst = plan_disable_uninstall(
            BiometricKind::Fprint,
            &BiometricDistroFamily::Arch,
            &["fprintd".to_string()],
            false,
        );
        match arch_uninst {
            DisablePlan::RunUninstall { command } => {
                assert_eq!(command.program, "pkexec");
                assert!(
                    command
                        .display_line()
                        .contains("pacman -Rns --noconfirm fprintd || pacman -R --noconfirm fprintd")
                );
            }
            DisablePlan::NoPackageChange { .. } => panic!("expected RunUninstall"),
        }

        let root = make_temp_root("disable-fail", true, false);
        let st = fake_status(BiometricKind::Fprint, BiometricDistroFamily::Arch);
        let plan = plan_disable_uninstall(
            BiometricKind::Fprint,
            &st.distro_family,
            &["fprintd".to_string()],
            false,
        );

        // Simula cancelación de pkexec: nimbo.conf pasa a false, pero ok=false y pkg_removed=false.
        let cancelled = finish_disable_with_plan(
            &root,
            &st,
            plan,
            DisableExecOpts {
                kind: BiometricKind::Fprint,
                dry_run: false,
                no_reload: true,
            },
            |_| Ok(false),
            || true,
        );
        assert!(!cancelled.ok);
        assert!(!cancelled.enabled_in_conf);
        assert!(cancelled.pkg_installed);
        assert!(!cancelled.pkg_removed);
        assert!(
            fs::read_to_string(root.join("dots/nimbo/nimbo.conf"))
                .unwrap()
                .contains("biometric_fprint = false")
        );

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_dry_run_does_not_modify_nimbo_conf_and_enroll_terminal_args() {
        let root = make_temp_root("dryrun", false, false);
        let before = fs::read_to_string(root.join("dots/nimbo/nimbo.conf")).unwrap();

        let en = run_enable(&root, BiometricKind::Howdy, true, true);
        assert!(en.dry_run);
        if matches!(en.distro_family, BiometricDistroFamily::Arch)
            && en.install_method == "aur-terminal"
        {
            assert!(en.ok);
            assert!(en.commands.iter().any(|c| c.contains("howdy")));
        }

        let enroll_fp = plan_enroll_command(BiometricKind::Fprint, Some("kitty")).unwrap();
        assert_eq!(enroll_fp.program, "kitty");
        assert!(enroll_fp.args.contains(&BIOMETRIC_SETUP_CLASS.to_string()));
        assert!(enroll_fp.display_line().contains("fprintd-enroll"));

        let enroll_hw = plan_enroll_command(BiometricKind::Howdy, Some("foot")).unwrap();
        assert_eq!(enroll_hw.program, "foot");
        assert!(enroll_hw.args.contains(&"--app-id".to_string()));
        assert!(enroll_hw.display_line().contains("sudo howdy add"));

        let after = fs::read_to_string(root.join("dots/nimbo/nimbo.conf")).unwrap();
        assert_eq!(before, after);
        let _ = fs::remove_dir_all(&root);
    }
}
