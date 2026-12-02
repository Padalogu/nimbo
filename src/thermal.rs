use std::collections::BTreeMap;
use std::fs;
use std::io::Write;
use std::os::unix::fs::OpenOptionsExt;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::thread;
use std::time::{Duration, Instant};

use crate::codec::json_escape;

const SAMPLE_WINDOW_MS: u64 = 150;

pub const SINGLE_GPU_DGPU_LABEL: &str = "N/A (sistema de GPU única)";

#[derive(Debug, Clone)]
pub struct ThermalSnapshot {
    pub cpu_usage_pct: f64,
    pub gpu_usage_pct: u32,
    pub igpu_model: String,
    pub cpu_temp_c: Option<f64>,
    pub gpu_temp_c: Option<f64>,
    pub has_dgpu: bool,
    pub dgpu_name: String,
    pub dgpu_power_state: String,
    pub dgpu_usage_pct: u32,
    pub dgpu_temp_c: Option<f64>,
    pub dgpu_vram_used_mib: u64,
    pub dgpu_vram_total_mib: Option<u64>,
    pub dgpu_power_watts: Option<f64>,
    pub nvme_temp_c: Option<f64>,
    pub ram_temp_c: Option<f64>,
    pub board_temp_c: Option<f64>,
    pub package_power_watts: Option<f64>,
    pub battery_pct: Option<u32>,
    pub battery_status: String,
    pub brightness_pct: Option<u32>,
    pub net_rx_kibs: f64,
    pub net_tx_kibs: f64,
    pub fans_rpm: Vec<(String, u64)>,
    pub shell_processes: Vec<ProcessFootprint>,
}

#[derive(Debug, Clone)]
pub struct ProcessFootprint {
    pub pid: u32,
    pub name: String,
    pub cmdline: String,
    pub rss_mib: f64,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DrmGpuEntry {
    pub dev_dir: PathBuf,
    pub vendor: String,
    pub boot_vga: String,
    pub runtime_status: String,
    pub pci_id: Option<String>,
    pub subsys_id: Option<String>,
    pub slot_key: String,
}

struct DgpuTelemetry {
    present: bool,
    name: String,
    power_state: String,
    usage_pct: u32,
    temp_c: Option<f64>,
    vram_used_mib: u64,
    vram_total_mib: Option<u64>,
    power_watts: Option<f64>,
}

/// Prioridad explícita para sensores hwmon de potencia de paquete CPU/APU:
/// - `Some(2)`: `zenpower*` / `k10temp` / `amd_energy` (máxima prioridad)
/// - `Some(1)`: `amdgpu` PPT únicamente cuando corresponde a una iGPU
/// - `None`: cualquier otro sensor (`ucsi_source_psy`, `BAT0`, `ACAD`, HID, dGPU...) — jamás usado
fn hwmon_package_power_priority(chip_name: &str, is_igpu_device: bool) -> Option<u8> {
    if chip_name.starts_with("zenpower") || chip_name == "k10temp" || chip_name == "amd_energy" {
        Some(2)
    } else if chip_name == "amdgpu" && is_igpu_device {
        Some(1)
    } else {
        None
    }
}

fn is_hwmon_igpu(hwmon_path: &Path) -> bool {
    let boot_vga = fs::read_to_string(hwmon_path.join("device/boot_vga"))
        .unwrap_or_default()
        .trim()
        .to_string();
    if boot_vga == "1" {
        return true;
    }
    if boot_vga == "0" {
        return false;
    }
    true
}

/// Lee directamente `/sys/class/hwmon`, `/sys/class/drm`, `/sys/class/power_supply`,
/// `/sys/class/backlight` y `/proc` preservando `D3cold` en GPUs suspendidas.
pub fn read_thermal_snapshot() -> ThermalSnapshot {
    let mut cpu_temp_c = None;
    let mut gpu_temp_c = None;
    let mut nvme_temp_c = None;
    let mut ram_temp_c = None;
    let mut board_temp_c = None;
    let mut best_hwmon_power: Option<(u8, f64)> = None;
    let mut fans_rpm = Vec::new();

    if let Ok(entries) = fs::read_dir("/sys/class/hwmon") {
        let mut sorted_entries: Vec<_> = entries.flatten().collect();
        sorted_entries.sort_by_key(|a| a.file_name());

        for entry in sorted_entries {
            let path = entry.path();
            let chip_name = fs::read_to_string(path.join("name"))
                .unwrap_or_default()
                .trim()
                .to_string();

            // Lectura de ventiladores (fan*_input)
            for idx in 1..=6 {
                let fan_file = path.join(format!("fan{idx}_input"));
                if let Some(val) = read_u64(&fan_file) {
                    fans_rpm.push((format!("{chip_name}:fan{idx}"), val));
                }
            }

            // Lectura de potencia en microwatts con prioridad explícita (sin comodines)
            if let Some(prio) = hwmon_package_power_priority(&chip_name, is_hwmon_igpu(&path)) {
                let power_file = if path.join("power1_average").exists() {
                    path.join("power1_average")
                } else {
                    path.join("power1_input")
                };
                if let Some(uw) = read_u64(&power_file)
                    && uw > 0
                {
                    let watts = (uw as f64) / 1_000_000.0;
                    if best_hwmon_power.is_none_or(|(best_p, _)| prio > best_p) {
                        best_hwmon_power = Some((prio, watts));
                    }
                }
            }

            // Lectura de temperaturas en miligrados Celsius (temp1_input)
            if let Some(mc) = read_u64(&path.join("temp1_input")) {
                let temp_c = (mc as f64) / 1000.0;
                if chip_name.contains("k10temp")
                    || chip_name.contains("coretemp")
                    || chip_name.contains("zenpower")
                {
                    cpu_temp_c = Some(temp_c);
                } else if (chip_name.contains("amdgpu") && is_hwmon_igpu(&path))
                    || chip_name.contains("i915")
                    || chip_name.contains("xe")
                {
                    gpu_temp_c = Some(temp_c);
                } else if chip_name.contains("nvme") {
                    nvme_temp_c = Some(temp_c);
                } else if chip_name.contains("spd5118") {
                    ram_temp_c = Some(
                        ram_temp_c
                            .map(|prev: f64| prev.max(temp_c))
                            .unwrap_or(temp_c),
                    );
                } else if chip_name.contains("acpitz") {
                    board_temp_c = Some(temp_c);
                    if cpu_temp_c.is_none() {
                        cpu_temp_c = Some(temp_c);
                    }
                }
            }
        }
    }

    fans_rpm.sort_by(|a, b| a.0.cmp(&b.0));
    let shell_processes = scan_desktop_processes();

    let gpus = enumerate_drm_gpus();
    let (primary_idx, secondary_idx) = classify_drm_gpus(&gpus);

    let gpu_usage_pct = read_gpu_busy_pct(&gpus, primary_idx);
    let igpu_model = resolve_primary_gpu_model(&gpus, primary_idx);
    let dgpu = read_dgpu_telemetry(&gpus, secondary_idx);
    let (battery_pct, battery_status) = read_battery();
    let brightness_pct = read_brightness_pct();

    // Ventana diferencial pura (150 ms): se toma DESPUÉS de escanear /proc y consultar dGPU
    // para que nimbo esté 100% dormido durante la ventana y no mida su propio pico de CPU.
    let need_rapl = best_hwmon_power.is_none();
    let rapl_t0 = if need_rapl { read_rapl_energy_uj() } else { None };
    let cpu_t0 = read_proc_stat_cpu();
    let net_t0 = read_proc_net_bytes();
    let t_start = Instant::now();

    thread::sleep(Duration::from_millis(SAMPLE_WINDOW_MS));

    let dt_secs = t_start.elapsed().as_secs_f64().max(0.001);
    let cpu_t1 = read_proc_stat_cpu();
    let net_t1 = read_proc_net_bytes();
    let rapl_t1 = if need_rapl { read_rapl_energy_uj() } else { None };

    let package_power_watts = best_hwmon_power
        .map(|(_, w)| w)
        .or_else(|| compute_rapl_watts(rapl_t0, rapl_t1, dt_secs));

    let cpu_usage_pct = match (cpu_t0, cpu_t1) {
        (Some((tot0, idle0)), Some((tot1, idle1))) if tot1 > tot0 => {
            let dt = (tot1 - tot0) as f64;
            let didle = idle1.saturating_sub(idle0) as f64;
            let busy = (dt - didle).max(0.0);
            let pct = ((busy * 100.0) / dt).clamp(0.0, 100.0);
            (pct * 10.0).round() / 10.0
        }
        _ => 0.0,
    };

    let net_rx_kibs = ((net_t1.0.saturating_sub(net_t0.0)) as f64 / 1024.0) / dt_secs;
    let net_tx_kibs = ((net_t1.1.saturating_sub(net_t0.1)) as f64 / 1024.0) / dt_secs;

    ThermalSnapshot {
        cpu_usage_pct,
        gpu_usage_pct,
        igpu_model,
        cpu_temp_c,
        gpu_temp_c,
        has_dgpu: dgpu.present,
        dgpu_name: dgpu.name,
        dgpu_power_state: dgpu.power_state,
        dgpu_usage_pct: dgpu.usage_pct,
        dgpu_temp_c: dgpu.temp_c,
        dgpu_vram_used_mib: dgpu.vram_used_mib,
        dgpu_vram_total_mib: dgpu.vram_total_mib,
        dgpu_power_watts: dgpu.power_watts,
        nvme_temp_c,
        ram_temp_c,
        board_temp_c,
        package_power_watts,
        battery_pct,
        battery_status,
        brightness_pct,
        net_rx_kibs,
        net_tx_kibs,
        fans_rpm,
        shell_processes,
    }
}

fn read_rapl_energy_uj() -> Option<u64> {
    read_u64(Path::new("/sys/class/powercap/intel-rapl:0/energy_uj"))
}

fn compute_rapl_watts(e0: Option<u64>, e1: Option<u64>, dt_secs: f64) -> Option<f64> {
    let (v0, v1) = (e0?, e1?);
    let delta_uj = if v1 >= v0 {
        v1 - v0
    } else {
        let max_range = read_u64(Path::new(
            "/sys/class/powercap/intel-rapl:0/max_energy_range_uj",
        ))?;
        max_range.saturating_sub(v0).saturating_add(v1)
    };
    if delta_uj == 0 {
        return None;
    }
    Some((delta_uj as f64 / 1_000_000.0) / dt_secs)
}

fn read_proc_stat_cpu() -> Option<(u64, u64)> {
    let content = fs::read_to_string("/proc/stat").ok()?;
    let line = content.lines().next()?;
    let mut parts = line.split_whitespace();
    if parts.next()? != "cpu" {
        return None;
    }
    let vals: Vec<u64> = parts.filter_map(|p| p.parse::<u64>().ok()).collect();
    if vals.len() < 4 {
        return None;
    }
    let total: u64 = vals.iter().sum();
    let idle = vals[3] + vals.get(4).copied().unwrap_or(0);
    Some((total, idle))
}

fn read_proc_net_bytes() -> (u64, u64) {
    let Ok(content) = fs::read_to_string("/proc/net/dev") else {
        return (0, 0);
    };
    let mut rx_total = 0u64;
    let mut tx_total = 0u64;
    for line in content.lines().skip(2) {
        let Some((iface, rest)) = line.split_once(':') else {
            continue;
        };
        let iface = iface.trim();
        if iface == "lo" {
            continue;
        }
        let cols: Vec<u64> = rest
            .split_whitespace()
            .filter_map(|v| v.parse::<u64>().ok())
            .collect();
        if cols.len() >= 9 {
            rx_total = rx_total.saturating_add(cols[0]);
            tx_total = tx_total.saturating_add(cols[8]);
        }
    }
    (rx_total, tx_total)
}

fn is_drm_card_name(name: &str) -> bool {
    name.strip_prefix("card")
        .is_some_and(|rest| !rest.is_empty() && rest.chars().all(|c| c.is_ascii_digit()))
}

fn enumerate_drm_gpus() -> Vec<DrmGpuEntry> {
    enumerate_drm_gpus_in(Path::new("/sys/class/drm"))
}

fn enumerate_drm_gpus_in(sys_drm_dir: &Path) -> Vec<DrmGpuEntry> {
    let Ok(entries) = fs::read_dir(sys_drm_dir) else {
        return Vec::new();
    };
    let mut card_paths: Vec<PathBuf> = entries
        .flatten()
        .filter_map(|e| {
            let fname = e.file_name();
            let s = fname.to_str()?;
            if is_drm_card_name(s) {
                Some(e.path())
            } else {
                None
            }
        })
        .collect();
    card_paths.sort();

    let mut gpus: Vec<DrmGpuEntry> = Vec::new();
    for card_path in card_paths {
        let dev_dir = card_path.join("device");
        let vendor = fs::read_to_string(dev_dir.join("vendor"))
            .unwrap_or_default()
            .trim()
            .to_ascii_lowercase();
        if vendor.is_empty() {
            continue;
        }
        let boot_vga = fs::read_to_string(dev_dir.join("boot_vga"))
            .unwrap_or_default()
            .trim()
            .to_string();
        let runtime_status = fs::read_to_string(dev_dir.join("power/runtime_status"))
            .unwrap_or_else(|_| "active".to_string())
            .trim()
            .to_string();
        let uevent = fs::read_to_string(dev_dir.join("uevent")).unwrap_or_default();
        let (pci_id, subsys_id, slot_name) = parse_uevent_ids(&uevent);
        let slot_key = slot_name.clone().unwrap_or_else(|| {
            fs::canonicalize(&dev_dir)
                .unwrap_or_else(|_| dev_dir.clone())
                .to_string_lossy()
                .into_owned()
        });

        // Deduplicar nodos DRM que apunten a la misma función PCI física
        if gpus.iter().any(|g| g.slot_key == slot_key) {
            continue;
        }

        gpus.push(DrmGpuEntry {
            dev_dir,
            vendor,
            boot_vga,
            runtime_status,
            pci_id,
            subsys_id,
            slot_key,
        });
    }
    gpus
}

/// Puntaje de preferencia para identificar la GPU primaria/integrada sin despertar GPUs suspendidas.
fn igpu_rank(boot_vga: &str, vendor: &str) -> u8 {
    let is_igpu_vendor = vendor == "0x1002" || vendor == "0x8086";
    match (boot_vga == "1", is_igpu_vendor) {
        (true, true) => 4,
        (true, false) => 3,
        (false, true) => 2,
        (false, false) if vendor != "0x10de" => 1,
        _ => 0,
    }
}

/// Clasifica la topología de GPUs en `(primaria_idx, dgpu_secundaria_idx)`:
/// - En equipos con una única GPU en el bus PCI (APU portátil o escritorio con 1 sola tarjeta),
///   devuelve `(Some(0), None)` -> `has_dgpu = false` ("N/A (sistema de GPU única)").
/// - En equipos híbridos (iGPU + dGPU NVIDIA/AMD/Arc), devuelve `(Some(igpu), Some(dgpu))` -> `has_dgpu = true`.
pub fn classify_drm_gpus(gpus: &[DrmGpuEntry]) -> (Option<usize>, Option<usize>) {
    if gpus.is_empty() {
        return (None, None);
    }
    if gpus.len() == 1 {
        // Una única GPU en el bus PCI: actúa como GPU principal del sistema; no existe GPU secundaria dedicada.
        return (Some(0), None);
    }

    let mut best_primary: Option<(u8, usize)> = None;
    for (idx, g) in gpus.iter().enumerate() {
        let rank = igpu_rank(&g.boot_vga, &g.vendor);
        if rank > 0 && best_primary.is_none_or(|(best_r, _)| rank > best_r) {
            best_primary = Some((rank, idx));
        }
    }
    let primary_idx = best_primary.map(|(_, idx)| idx).or(Some(0));

    // Seleccionar la mejor GPU secundaria distinta de la primaria (priorizando NVIDIA 0x10de o boot_vga=0)
    let mut best_secondary: Option<(u8, usize)> = None;
    for (idx, g) in gpus.iter().enumerate() {
        if Some(idx) == primary_idx {
            continue;
        }
        let sec_prio = if g.vendor == "0x10de" {
            3
        } else if g.boot_vga == "0" {
            2
        } else {
            1
        };
        if best_secondary.is_none_or(|(best_s, _)| sec_prio > best_s) {
            best_secondary = Some((sec_prio, idx));
        }
    }

    (primary_idx, best_secondary.map(|(_, idx)| idx))
}

fn read_gpu_busy_pct(gpus: &[DrmGpuEntry], primary_idx: Option<usize>) -> u32 {
    let Some(idx) = primary_idx else {
        return 0;
    };
    let g = &gpus[idx];
    if g.runtime_status.to_ascii_lowercase().starts_with("suspended") {
        return 0;
    }
    if let Some(val) = read_u64(&g.dev_dir.join("gpu_busy_percent")) {
        return (val as u32).min(100);
    }
    0
}

fn parse_uevent_ids(uevent_raw: &str) -> (Option<String>, Option<String>, Option<String>) {
    let mut pci_id = None;
    let mut subsys_id = None;
    let mut slot_name = None;
    for line in uevent_raw.lines() {
        if let Some(val) = line.strip_prefix("PCI_ID=") {
            pci_id = Some(val.trim().to_string());
        } else if let Some(val) = line.strip_prefix("PCI_SUBSYS_ID=") {
            subsys_id = Some(val.trim().to_string());
        } else if let Some(val) = line.strip_prefix("PCI_SLOT_NAME=") {
            slot_name = Some(val.trim().to_string());
        }
    }
    (pci_id, subsys_id, slot_name)
}

fn resolve_gpu_pci_model(g: &DrmGpuEntry, fallback_prefix: &str) -> String {
    let Some(ref pci_id_str) = g.pci_id else {
        return fallback_prefix.to_string();
    };

    if let Some((vendor_hex, device_hex)) = pci_id_str.split_once(':') {
        for ids_path in [
            "/usr/share/hwdata/pci.ids",
            "/usr/share/misc/pci.ids",
            "/usr/share/pci.ids",
        ] {
            if let Ok(content) = fs::read_to_string(ids_path)
                && let Some(model) = lookup_pci_device_name(
                    &content,
                    vendor_hex,
                    device_hex,
                    g.subsys_id.as_deref(),
                )
            {
                return model;
            }
        }
    }

    format!("{fallback_prefix} (PCI {pci_id_str})")
}

fn resolve_primary_gpu_model(gpus: &[DrmGpuEntry], primary_idx: Option<usize>) -> String {
    let Some(idx) = primary_idx else {
        return "Sin GPU detectada".to_string();
    };
    let g = &gpus[idx];
    if g.vendor == "0x10de"
        && let Some(model) = read_nvidia_proc_model(Some(&g.slot_key))
    {
        return model;
    }
    resolve_gpu_pci_model(g, "Integrated GPU")
}

/// Busca `vendor_hex:device_hex` (y opcionalmente `subsys_id`) en `pci.ids`.
pub fn lookup_pci_device_name(
    pci_ids_content: &str,
    vendor_hex: &str,
    device_hex: &str,
    subsys_id: Option<&str>,
) -> Option<String> {
    let mut in_vendor = false;
    let mut in_device = false;
    let mut vendor_label = String::new();
    let mut device_label: Option<String> = None;
    let mut subsys_label: Option<String> = None;

    let subsys_pair = subsys_id.and_then(|s| s.split_once(':'));

    for line in pci_ids_content.lines() {
        if line.is_empty() || line.starts_with('#') {
            continue;
        }

        if let Some(sub_rest) = line.strip_prefix("\t\t") {
            if in_device
                && let Some((sv, sd)) = subsys_pair
            {
                let mut parts = sub_rest.split_whitespace();
                if let (Some(f_sv), Some(f_sd)) = (parts.next(), parts.next())
                    && f_sv.eq_ignore_ascii_case(sv)
                    && f_sd.eq_ignore_ascii_case(sd)
                {
                    let prefix_len = f_sv.len() + 1 + f_sd.len();
                    if sub_rest.len() > prefix_len {
                        let name = sub_rest[prefix_len..].trim();
                        if !name.is_empty() {
                            subsys_label = Some(name.to_string());
                        }
                    }
                }
            }
            continue;
        }

        if let Some(dev_rest) = line.strip_prefix('\t') {
            if !in_vendor {
                continue;
            }
            if dev_rest.len() >= 4 {
                let did = &dev_rest[..4];
                if did.eq_ignore_ascii_case(device_hex)
                    && dev_rest[4..].starts_with(char::is_whitespace)
                {
                    device_label = Some(dev_rest[4..].trim().to_string());
                    in_device = true;
                } else if in_device {
                    break;
                }
            }
            continue;
        }

        if line.starts_with("C ") {
            if in_vendor {
                break;
            }
            continue;
        }

        if line.len() >= 4 {
            let vid = &line[..4];
            if vid.chars().all(|c| c.is_ascii_hexdigit())
                && line[4..].starts_with(char::is_whitespace)
            {
                if vid.eq_ignore_ascii_case(vendor_hex) {
                    in_vendor = true;
                    vendor_label = line[4..].trim().to_string();
                } else if in_vendor {
                    break;
                }
            }
        }
    }

    let dev = device_label?;
    let short_vendor = if vendor_hex.eq_ignore_ascii_case("1002") {
        "AMD"
    } else if vendor_hex.eq_ignore_ascii_case("8086") {
        "Intel"
    } else if vendor_hex.eq_ignore_ascii_case("10de") {
        "NVIDIA"
    } else {
        vendor_label.as_str()
    };

    let base_name = if let Some(sub) = subsys_label
        && (sub.contains("Radeon")
            || sub.contains("Iris")
            || sub.contains("Arc")
            || sub.contains("GeForce"))
    {
        format!("{dev} ({sub})")
    } else {
        dev
    };

    if short_vendor.is_empty()
        || base_name
            .to_ascii_lowercase()
            .starts_with(&short_vendor.to_ascii_lowercase())
    {
        Some(base_name)
    } else {
        Some(format!("{short_vendor} {base_name}"))
    }
}

fn parse_nvidia_proc_model(info_text: &str) -> Option<String> {
    for line in info_text.lines() {
        if let Some(rest) = line.strip_prefix("Model:") {
            let model = rest.trim();
            if !model.is_empty() {
                return Some(model.to_string());
            }
        }
    }
    None
}

fn read_nvidia_proc_model(slot_hint: Option<&str>) -> Option<String> {
    let base = Path::new("/proc/driver/nvidia/gpus");
    if let Some(slot) = slot_hint
        && let Ok(info) = fs::read_to_string(base.join(slot).join("information"))
        && let Some(m) = parse_nvidia_proc_model(&info)
    {
        return Some(m);
    }

    let entries = fs::read_dir(base).ok()?;
    let mut dirs: Vec<_> = entries.flatten().collect();
    dirs.sort_by_key(|e| e.file_name());
    for entry in dirs {
        if let Ok(info) = fs::read_to_string(entry.path().join("information"))
            && let Some(m) = parse_nvidia_proc_model(&info)
        {
            return Some(m);
        }
    }
    None
}

fn dgpu_vram_cache_path() -> Option<PathBuf> {
    if let Ok(xdg) = std::env::var("XDG_RUNTIME_DIR")
        && !xdg.trim().is_empty()
    {
        return Some(PathBuf::from(xdg).join("nimbo-dgpu-vram.cache"));
    }
    None
}

fn read_cached_dgpu_vram() -> Option<u64> {
    let path = dgpu_vram_cache_path()?;
    read_u64(&path).filter(|&v| v > 0)
}

fn write_cached_dgpu_vram(vram_mib: u64) {
    if vram_mib == 0 {
        return;
    }
    let Some(path) = dgpu_vram_cache_path() else {
        return;
    };
    let tmp_path = PathBuf::from(format!("{}.tmp", path.display()));
    let open_res = fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o600)
        .open(&tmp_path);
    if let Ok(mut f) = open_res {
        if f.write_all(vram_mib.to_string().as_bytes())
            .and_then(|()| f.sync_all())
            .is_ok()
        {
            drop(f);
            let _ = fs::rename(&tmp_path, &path);
        } else {
            let _ = fs::remove_file(&tmp_path);
        }
    }
}

fn read_dgpu_telemetry(gpus: &[DrmGpuEntry], secondary_idx: Option<usize>) -> DgpuTelemetry {
    let Some(idx) = secondary_idx else {
        return DgpuTelemetry {
            present: false,
            name: SINGLE_GPU_DGPU_LABEL.to_string(),
            power_state: SINGLE_GPU_DGPU_LABEL.to_string(),
            usage_pct: 0,
            temp_c: None,
            vram_used_mib: 0,
            vram_total_mib: None,
            power_watts: None,
        };
    };

    let g = &gpus[idx];
    let fallback_model = if g.vendor == "0x10de" {
        read_nvidia_proc_model(Some(&g.slot_key))
            .unwrap_or_else(|| resolve_gpu_pci_model(g, "Discrete GPU"))
    } else {
        resolve_gpu_pci_model(g, "Discrete GPU")
    };
    let cached_vram = read_cached_dgpu_vram();

    // Si la dGPU está en D3cold ("suspended"), jamás leemos registros MMIO ni invocamos nvidia-smi
    if g.runtime_status.to_ascii_lowercase().starts_with("suspended") {
        return DgpuTelemetry {
            present: true,
            name: fallback_model,
            power_state: "Suspendida (D3cold)".to_string(),
            usage_pct: 0,
            temp_c: None,
            vram_used_mib: 0,
            vram_total_mib: cached_vram,
            power_watts: Some(0.0),
        };
    }

    if g.vendor == "0x10de"
        && let Ok(out) = Command::new("nvidia-smi")
            .args([
                "--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw",
                "--format=csv,noheader,nounits",
            ])
            .output()
        && out.status.success()
    {
        let text = String::from_utf8_lossy(&out.stdout);
        if let Some(line) = text.lines().next() {
            let cols: Vec<&str> = line.split(',').map(|s| s.trim()).collect();
            if cols.len() >= 6 {
                let smi_name = cols[0];
                let name = if smi_name.is_empty() {
                    fallback_model
                } else {
                    smi_name.to_string()
                };
                let usage = cols[1].parse::<u32>().unwrap_or(0).min(100);
                let vram_used = cols[2].parse::<u64>().unwrap_or(0);
                let vram_total = cols[3].parse::<u64>().ok().filter(|&v| v > 0);
                if let Some(total) = vram_total {
                    write_cached_dgpu_vram(total);
                }
                let temp = cols[4].parse::<f64>().ok();
                let watts = cols[5].parse::<f64>().ok();
                return DgpuTelemetry {
                    present: true,
                    name,
                    power_state: "Activa".to_string(),
                    usage_pct: usage,
                    temp_c: temp,
                    vram_used_mib: vram_used,
                    vram_total_mib: vram_total.or(cached_vram),
                    power_watts: watts,
                };
            }
        }
    }

    // Lectura sysfs para dGPUs AMD/Intel activas (o fallback NVIDIA sin nvidia-smi)
    let usage = read_u64(&g.dev_dir.join("gpu_busy_percent"))
        .map(|v| (v as u32).min(100))
        .unwrap_or(0);
    let vram_used_mib = read_u64(&g.dev_dir.join("mem_info_vram_used"))
        .map(|b| b / (1024 * 1024))
        .unwrap_or(0);
    let vram_total_mib = read_u64(&g.dev_dir.join("mem_info_vram_total"))
        .map(|b| b / (1024 * 1024))
        .filter(|&v| v > 0)
        .or(cached_vram);

    DgpuTelemetry {
        present: true,
        name: fallback_model,
        power_state: g.runtime_status.clone(),
        usage_pct: usage,
        temp_c: None,
        vram_used_mib,
        vram_total_mib,
        power_watts: None,
    }
}

fn read_battery() -> (Option<u32>, String) {
    for bat in ["BAT0", "BAT1", "macsmc-battery"] {
        let base = Path::new("/sys/class/power_supply").join(bat);
        if let Some(cap) = read_u64(&base.join("capacity")) {
            let status = fs::read_to_string(base.join("status"))
                .unwrap_or_else(|_| "Unknown".to_string())
                .trim()
                .to_string();
            return (Some((cap as u32).min(100)), status);
        }
    }
    (None, "AC".to_string())
}

fn read_brightness_pct() -> Option<u32> {
    let entries = fs::read_dir("/sys/class/backlight").ok()?;
    let mut sorted: Vec<_> = entries.flatten().collect();
    sorted.sort_by_key(|e| e.file_name());
    for entry in sorted {
        let path = entry.path();
        let cur = read_u64(&path.join("brightness"))?;
        let max = read_u64(&path.join("max_brightness"))?;
        if let Some(pct) = (cur * 100).checked_div(max) {
            return Some(pct.min(100) as u32);
        }
    }
    None
}

fn scan_desktop_processes() -> Vec<ProcessFootprint> {
    let targets = [
        "Hyprland",
        "quickshell",
        "qs",
        "waywallen",
        "waywallen-layer",
        "waywallen-wesce",
        "waybar",
        "awww-daemon",
        "swww-daemon",
        "hypridle",
        "hyprpaper",
        "swaync",
        "ags",
    ];
    let mut results = Vec::new();

    let Ok(proc_entries) = fs::read_dir("/proc") else {
        return results;
    };

    for entry in proc_entries.flatten() {
        let fname = entry.file_name();
        let Some(pid_str) = fname.to_str() else {
            continue;
        };
        let Ok(pid) = pid_str.parse::<u32>() else {
            continue;
        };

        let proc_path = entry.path();
        let comm = fs::read_to_string(proc_path.join("comm"))
            .unwrap_or_default()
            .trim()
            .to_string();

        if !targets.iter().any(|t| comm.eq_ignore_ascii_case(t)) {
            continue;
        }

        let cmdline_raw = fs::read(proc_path.join("cmdline")).unwrap_or_default();
        let cmdline = cmdline_raw
            .split(|b| *b == 0)
            .filter(|s| !s.is_empty())
            .map(|s| String::from_utf8_lossy(s).into_owned())
            .collect::<Vec<_>>()
            .join(" ");

        let rss_kib = read_proc_rss_kib(&proc_path.join("status"));
        results.push(ProcessFootprint {
            pid,
            name: comm,
            cmdline,
            rss_mib: (rss_kib as f64) / 1024.0,
        });
    }

    results.sort_by(|a, b| {
        b.rss_mib
            .partial_cmp(&a.rss_mib)
            .unwrap_or(std::cmp::Ordering::Equal)
    });
    results
}

fn read_proc_rss_kib(status_path: &Path) -> u64 {
    let content = fs::read_to_string(status_path).unwrap_or_default();
    let mut vm_rss = 0u64;
    let mut rss_anon = 0u64;
    let mut rss_shmem = 0u64;
    for line in content.lines() {
        if let Some(rest) = line.strip_prefix("VmRSS:") {
            vm_rss = rest
                .split_whitespace()
                .next()
                .and_then(|v| v.parse::<u64>().ok())
                .unwrap_or(0);
        } else if let Some(rest) = line.strip_prefix("RssAnon:") {
            rss_anon = rest
                .split_whitespace()
                .next()
                .and_then(|v| v.parse::<u64>().ok())
                .unwrap_or(0);
        } else if let Some(rest) = line.strip_prefix("RssShmem:") {
            rss_shmem = rest
                .split_whitespace()
                .next()
                .and_then(|v| v.parse::<u64>().ok())
                .unwrap_or(0);
        }
    }
    let private_and_shmem = rss_anon.saturating_add(rss_shmem);
    if private_and_shmem > 0 {
        private_and_shmem
    } else {
        vm_rss
    }
}

fn read_u64(path: &Path) -> Option<u64> {
    fs::read_to_string(path).ok()?.trim().parse::<u64>().ok()
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GpuNodeDescriptor {
    pub role: String,
    pub card_name: String,
    pub dev_node: String,
    pub by_path_card: String,
    pub by_path_render: Option<String>,
    pub pci_slot: String,
    pub vendor: String,
    pub pci_id: Option<String>,
    pub model: String,
    pub boot_vga: bool,
    pub runtime_status: String,
    pub d3cold: bool,
}

impl GpuNodeDescriptor {
    pub fn to_json(&self) -> String {
        let render_json = self
            .by_path_render
            .as_ref()
            .map(|r| format!("\"{}\"", json_escape(r)))
            .unwrap_or_else(|| "null".to_string());
        let pci_id_json = self
            .pci_id
            .as_ref()
            .map(|id| format!("\"{}\"", json_escape(id)))
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"role\":\"{}\",\"card\":\"{}\",\"dev_node\":\"{}\",\"by_path\":\"{}\",\"render_by_path\":{},\"pci_slot\":\"{}\",\"vendor\":\"{}\",\"pci_id\":{},\"model\":\"{}\",\"boot_vga\":{},\"runtime_status\":\"{}\",\"d3cold\":{}}}",
            json_escape(&self.role),
            json_escape(&self.card_name),
            json_escape(&self.dev_node),
            json_escape(&self.by_path_card),
            render_json,
            json_escape(&self.pci_slot),
            json_escape(&self.vendor),
            pci_id_json,
            json_escape(&self.model),
            self.boot_vga,
            json_escape(&self.runtime_status),
            self.d3cold,
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GpuTopologyReport {
    pub hybrid: bool,
    pub aq_drm_devices: String,
    pub devices: Vec<GpuNodeDescriptor>,
}

impl GpuTopologyReport {
    pub fn primary(&self) -> Option<&GpuNodeDescriptor> {
        self.devices.iter().find(|d| d.role == "primary")
    }

    pub fn secondary(&self) -> Option<&GpuNodeDescriptor> {
        self.devices.iter().find(|d| d.role == "secondary")
    }

    pub fn to_status_json(&self) -> String {
        let primary_json = self
            .primary()
            .map(GpuNodeDescriptor::to_json)
            .unwrap_or_else(|| "null".to_string());
        let secondary_json = self
            .secondary()
            .map(GpuNodeDescriptor::to_json)
            .unwrap_or_else(|| "null".to_string());
        let gpus_json = self
            .devices
            .iter()
            .map(GpuNodeDescriptor::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"hybrid\":{},\"aq_drm_devices\":\"{}\",\"primary\":{},\"secondary\":{},\"gpus\":[{}]}}",
            self.hybrid,
            json_escape(&self.aq_drm_devices),
            primary_json,
            secondary_json,
            gpus_json,
        )
    }

    pub fn to_drm_env_json(&self) -> String {
        let export_line = format!("AQ_DRM_DEVICES={}", self.aq_drm_devices);
        let prim_by_path = self
            .primary()
            .map(|p| format!("\"{}\"", json_escape(&p.by_path_card)))
            .unwrap_or_else(|| "null".to_string());
        let sec_by_path = self
            .secondary()
            .map(|s| format!("\"{}\"", json_escape(&s.by_path_card)))
            .unwrap_or_else(|| "null".to_string());
        let paths_arr = self
            .devices
            .iter()
            .map(|d| format!("\"{}\"", json_escape(&d.by_path_card)))
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"env_var\":\"AQ_DRM_DEVICES\",\"value\":\"{}\",\"export\":\"{}\",\"hybrid\":{},\"primary_by_path\":{},\"secondary_by_path\":{},\"devices\":[{}]}}",
            json_escape(&self.aq_drm_devices),
            json_escape(&export_line),
            self.hybrid,
            prim_by_path,
            sec_by_path,
            paths_arr,
        )
    }
}

/// Resuelve determinísticamente todas las GPUs DRM hacia sus symlinks PCI inmutables
/// `/dev/dri/by-path/pci-...-card` (iGPU `0x1002`/`0x8086` primero, dGPU `0x10de` después)
/// usando únicamente `read_link` + atributos pasivos de `sysfs`/`procfs` (jamás despierta `D3cold`).
pub fn resolve_gpu_topology() -> GpuTopologyReport {
    resolve_gpu_topology_from_dirs(Path::new("/sys/class/drm"), Path::new("/dev/dri/by-path"))
}

pub fn resolve_gpu_topology_from_dirs(
    sys_drm_dir: &Path,
    dri_by_path_dir: &Path,
) -> GpuTopologyReport {
    let mut card_to_by_path: BTreeMap<String, PathBuf> = BTreeMap::new();
    let mut prefix_to_render: BTreeMap<String, PathBuf> = BTreeMap::new();

    if let Ok(entries) = fs::read_dir(dri_by_path_dir) {
        let mut sorted: Vec<_> = entries.flatten().collect();
        sorted.sort_by_key(|e| e.file_name());
        for entry in sorted {
            let fname_os = entry.file_name();
            let Some(fname) = fname_os.to_str() else {
                continue;
            };
            let full_link_path = entry.path();
            if let Some(prefix) = fname.strip_suffix("-card") {
                if let Ok(target) = fs::read_link(&full_link_path)
                    && let Some(card_str) = target.file_name().and_then(|s| s.to_str())
                {
                    card_to_by_path.insert(card_str.to_string(), full_link_path);
                } else {
                    card_to_by_path.insert(prefix.to_string(), full_link_path);
                }
            } else if let Some(prefix) = fname.strip_suffix("-render") {
                prefix_to_render.insert(prefix.to_string(), full_link_path);
            }
        }
    }

    let gpus = enumerate_drm_gpus_in(sys_drm_dir);
    let (primary_idx, secondary_idx) = classify_drm_gpus(&gpus);

    let mut ordered_indices: Vec<(usize, &'static str)> = Vec::with_capacity(gpus.len());
    if let Some(p) = primary_idx {
        ordered_indices.push((p, "primary"));
    }
    if let Some(s) = secondary_idx {
        ordered_indices.push((s, "secondary"));
    }
    let mut extra_indices: Vec<usize> = (0..gpus.len())
        .filter(|i| Some(*i) != primary_idx && Some(*i) != secondary_idx)
        .collect();
    extra_indices.sort_by(|&a, &b| gpus[a].slot_key.cmp(&gpus[b].slot_key));
    for idx in extra_indices {
        ordered_indices.push((idx, "auxiliary"));
    }

    let mut devices = Vec::with_capacity(ordered_indices.len());
    for (idx, role) in ordered_indices {
        let g = &gpus[idx];
        let card_name = g
            .dev_dir
            .parent()
            .and_then(|p| p.file_name())
            .and_then(|s| s.to_str())
            .unwrap_or("card0")
            .to_string();
        let dev_node = format!("/dev/dri/{card_name}");

        let by_path_buf = card_to_by_path
            .get(&card_name)
            .cloned()
            .or_else(|| {
                let candidate = dri_by_path_dir.join(format!("pci-{}-card", g.slot_key));
                if fs::symlink_metadata(&candidate).is_ok() {
                    Some(candidate)
                } else {
                    None
                }
            })
            .unwrap_or_else(|| PathBuf::from(&dev_node));

        let by_path_render = by_path_buf
            .file_name()
            .and_then(|s| s.to_str())
            .and_then(|s| s.strip_suffix("-card"))
            .and_then(|prefix| prefix_to_render.get(prefix))
            .map(|p| p.to_string_lossy().into_owned());

        let fallback_label = if role == "primary" {
            "Integrated GPU"
        } else {
            "Discrete GPU"
        };
        let model = if g.vendor == "0x10de" {
            read_nvidia_proc_model(Some(&g.slot_key))
                .unwrap_or_else(|| resolve_gpu_pci_model(g, fallback_label))
        } else {
            resolve_gpu_pci_model(g, fallback_label)
        };

        let d3cold = g.runtime_status.to_ascii_lowercase().starts_with("suspended");

        devices.push(GpuNodeDescriptor {
            role: role.to_string(),
            card_name,
            dev_node,
            by_path_card: by_path_buf.to_string_lossy().into_owned(),
            by_path_render,
            pci_slot: g.slot_key.clone(),
            vendor: g.vendor.clone(),
            pci_id: g.pci_id.clone(),
            model,
            boot_vga: g.boot_vga == "1",
            runtime_status: g.runtime_status.clone(),
            d3cold,
        });
    }

    let aq_drm_devices = devices
        .iter()
        .map(|d| d.by_path_card.as_str())
        .collect::<Vec<_>>()
        .join(":");

    GpuTopologyReport {
        hybrid: secondary_idx.is_some(),
        aq_drm_devices,
        devices,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_hwmon_power_sensor_priority_rejects_usb_pd_and_batteries() {
        assert_eq!(hwmon_package_power_priority("zenpower", false), Some(2));
        assert_eq!(hwmon_package_power_priority("zenpower3", false), Some(2));
        assert_eq!(hwmon_package_power_priority("k10temp", false), Some(2));
        assert_eq!(hwmon_package_power_priority("amd_energy", false), Some(2));
        assert_eq!(hwmon_package_power_priority("amdgpu", true), Some(1));
        assert_eq!(hwmon_package_power_priority("amdgpu", false), None);
        assert_eq!(
            hwmon_package_power_priority("ucsi_source_psy_USBC000:001", false),
            None
        );
        assert_eq!(hwmon_package_power_priority("BAT0", false), None);
        assert_eq!(hwmon_package_power_priority("ACAD", false), None);
    }

    #[test]
    fn test_lookup_pci_device_name() {
        let sample = "\
# Syntax:
1002  Advanced Micro Devices, Inc. [AMD/ATI]
\t1114  Krackan [Radeon 840M / 860M Graphics]
\t1900  HawkPoint1
8086  Intel Corporation
\t7d55  Meteor Lake-P [Intel Arc Graphics]
10de  NVIDIA Corporation
\t28a1  AD107M [GeForce RTX 4050 Max-Q / Mobile]
";
        assert_eq!(
            lookup_pci_device_name(sample, "1002", "1900", None).as_deref(),
            Some("AMD HawkPoint1")
        );
        assert_eq!(
            lookup_pci_device_name(sample, "1002", "1114", None).as_deref(),
            Some("AMD Krackan [Radeon 840M / 860M Graphics]")
        );
        assert_eq!(
            lookup_pci_device_name(sample, "8086", "7D55", None).as_deref(),
            Some("Intel Meteor Lake-P [Intel Arc Graphics]")
        );
        assert_eq!(lookup_pci_device_name(sample, "1002", "ffff", None), None);
    }

    #[test]
    fn test_parse_nvidia_proc_model_and_drm_card_filter() {
        let info = "Model: \t\t NVIDIA GeForce RTX 4050 Laptop GPU\nIRQ: \t\t 52\n";
        assert_eq!(
            parse_nvidia_proc_model(info).as_deref(),
            Some("NVIDIA GeForce RTX 4050 Laptop GPU")
        );
        assert!(is_drm_card_name("card0"));
        assert!(is_drm_card_name("card12"));
        assert!(!is_drm_card_name("card1-HDMI-A-1"));
        assert!(!is_drm_card_name("renderD128"));
    }

    #[test]
    fn test_classify_drm_gpus_single_vs_hybrid() {
        let make_gpu = |slot: &str, vendor: &str, boot_vga: &str| DrmGpuEntry {
            dev_dir: PathBuf::from(format!("/sys/devices/{slot}")),
            vendor: vendor.to_string(),
            boot_vga: boot_vga.to_string(),
            runtime_status: "active".to_string(),
            pci_id: None,
            subsys_id: None,
            slot_key: slot.to_string(),
        };

        // 1. Sistema de GPU única (APU AMD o Intel): sin dGPU
        let single_apu = vec![make_gpu("0000:64:00.0", "0x1002", "1")];
        assert_eq!(classify_drm_gpus(&single_apu), (Some(0), None));
        let single_telem = read_dgpu_telemetry(&single_apu, None);
        assert!(!single_telem.present);
        assert_eq!(single_telem.name, SINGLE_GPU_DGPU_LABEL);

        // 2. Escritorio con 1 única tarjeta NVIDIA (boot_vga=1): sin segunda GPU dedicada
        let single_desktop_nv = vec![make_gpu("0000:01:00.0", "0x10de", "1")];
        assert_eq!(classify_drm_gpus(&single_desktop_nv), (Some(0), None));

        // 3. Portátil híbrido (card1=NVIDIA boot_vga=0, card2=AMD boot_vga=1)
        let hybrid = vec![
            make_gpu("0000:01:00.0", "0x10de", "0"),
            make_gpu("0000:64:00.0", "0x1002", "1"),
        ];
        assert_eq!(classify_drm_gpus(&hybrid), (Some(1), Some(0)));
    }

    #[test]
    fn test_deterministic_by_path_gpu_resolver_handles_boot_order_inversion_and_preserves_d3cold() {
        use std::os::unix::fs::symlink;
        use std::time::{SystemTime, UNIX_EPOCH};

        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let root = std::env::temp_dir().join(format!(
            "nimbo-gpu-bypath-test-{}-{nanos}",
            std::process::id()
        ));
        let sys_drm = root.join("sys_drm");
        let by_path = root.join("by_path");
        fs::create_dir_all(&sys_drm).unwrap();
        fs::create_dir_all(&by_path).unwrap();

        // Simular inversión del kernel: card0 = NVIDIA dGPU en D3cold (suspended), card1 = AMD iGPU activa
        let card0_dev = sys_drm.join("card0/device");
        let card0_pm = card0_dev.join("power");
        fs::create_dir_all(&card0_pm).unwrap();
        fs::write(card0_dev.join("vendor"), "0x10de\n").unwrap();
        fs::write(card0_dev.join("boot_vga"), "0\n").unwrap();
        fs::write(card0_pm.join("runtime_status"), "suspended\n").unwrap();
        fs::write(
            card0_dev.join("uevent"),
            "PCI_ID=10DE:28A1\nPCI_SLOT_NAME=0000:01:00.0\n",
        )
        .unwrap();

        let card1_dev = sys_drm.join("card1/device");
        let card1_pm = card1_dev.join("power");
        fs::create_dir_all(&card1_pm).unwrap();
        fs::write(card1_dev.join("vendor"), "0x1002\n").unwrap();
        fs::write(card1_dev.join("boot_vga"), "1\n").unwrap();
        fs::write(card1_pm.join("runtime_status"), "active\n").unwrap();
        fs::write(
            card1_dev.join("uevent"),
            "PCI_ID=1002:1900\nPCI_SLOT_NAME=0000:06:00.0\n",
        )
        .unwrap();

        // Symlinks en /dev/dri/by-path apuntando a ../card0 y ../card1
        symlink("../card0", by_path.join("pci-0000:01:00.0-card")).unwrap();
        symlink("../renderD128", by_path.join("pci-0000:01:00.0-render")).unwrap();
        symlink("../card1", by_path.join("pci-0000:06:00.0-card")).unwrap();
        symlink("../renderD129", by_path.join("pci-0000:06:00.0-render")).unwrap();

        let report = resolve_gpu_topology_from_dirs(&sys_drm, &by_path);
        assert!(report.hybrid);
        assert_eq!(report.devices.len(), 2);

        // Primaria SIEMPRE es la iGPU AMD (pci-0000:06:00.0-card), secundaria es NVIDIA en D3cold
        assert_eq!(report.devices[0].role, "primary");
        assert_eq!(report.devices[0].vendor, "0x1002");
        assert!(report.devices[0].by_path_card.ends_with("pci-0000:06:00.0-card"));
        assert!(!report.devices[0].d3cold);

        assert_eq!(report.devices[1].role, "secondary");
        assert_eq!(report.devices[1].vendor, "0x10de");
        assert!(report.devices[1].by_path_card.ends_with("pci-0000:01:00.0-card"));
        assert!(report.devices[1].d3cold);

        let expected_aq = format!(
            "{}:{}",
            by_path.join("pci-0000:06:00.0-card").display(),
            by_path.join("pci-0000:01:00.0-card").display()
        );
        assert_eq!(report.aq_drm_devices, expected_aq);

        let status_json = report.to_status_json();
        let env_json = report.to_drm_env_json();
        assert!(crate::codec::parse_json(&status_json).is_ok());
        assert!(crate::codec::parse_json(&env_json).is_ok());

        let _ = fs::remove_dir_all(&root);
    }
}
