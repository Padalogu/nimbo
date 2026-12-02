use std::collections::{BTreeMap, HashMap};
use std::fmt::Write as _;
use std::fs;
use std::io::{self, BufWriter, Write};
use std::path::{Path, PathBuf};
use std::process::Command;
use std::thread;
use std::time::{Duration, Instant};

use crate::codec::json_escape;
use crate::system::detect_system;
use crate::thermal::{SINGLE_GPU_DGPU_LABEL, resolve_gpu_topology};

const SNAPSHOT_DELTA_MS: u64 = 120;
const DF_CACHE_TTL_SECS: u64 = 15;
const DEFAULT_LIMIT: usize = 90;
const DEFAULT_INTERVAL_MS: u64 = 1500;
const MIN_INTERVAL_MS: u64 = 500;
const MAX_INTERVAL_MS: u64 = 5000;
const MIN_LIMIT: usize = 1;
const MAX_LIMIT: usize = 300;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MonitorSort {
    Cpu,
    Rss,
    Pid,
    Name,
}

impl MonitorSort {
    pub fn parse(raw: &str) -> Result<Self, String> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "cpu" => Ok(Self::Cpu),
            "rss" => Ok(Self::Rss),
            "pid" => Ok(Self::Pid),
            "name" => Ok(Self::Name),
            other => Err(format!(
                "Ordenamiento inválido '{other}'. Valores permitidos: cpu, rss, pid, name"
            )),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum OptimizeAction {
    Analyze,
    Eco { pid: u32, nice: i32 },
    Restore { pid: u32, nice: i32 },
    PowerProfile { profile: String },
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum MonitorCommand {
    Snapshot {
        limit: usize,
        sort: MonitorSort,
    },
    Stream {
        interval_ms: u64,
        limit: usize,
        sort: MonitorSort,
    },
    Signal {
        pid: u32,
        sig: String,
    },
    Optimize(OptimizeAction),
    Help,
}

fn parse_limit_val(raw: &str) -> Result<usize, String> {
    let val = raw
        .parse::<usize>()
        .map_err(|_| format!("Valor inválido para --limit: '{raw}'"))?;
    if !(MIN_LIMIT..=MAX_LIMIT).contains(&val) {
        return Err(format!(
            "--limit fuera de rango ({MIN_LIMIT}..={MAX_LIMIT}): {val}"
        ));
    }
    Ok(val)
}

fn parse_interval_val(raw: &str) -> Result<u64, String> {
    let val = raw
        .parse::<u64>()
        .map_err(|_| format!("Valor inválido para --interval-ms: '{raw}'"))?;
    if !(MIN_INTERVAL_MS..=MAX_INTERVAL_MS).contains(&val) {
        return Err(format!(
            "--interval-ms fuera de rango ({MIN_INTERVAL_MS}..={MAX_INTERVAL_MS}): {val}"
        ));
    }
    Ok(val)
}

fn parse_signal_name(raw: &str) -> Result<String, String> {
    let upper = raw.trim().to_ascii_uppercase();
    match upper.as_str() {
        "TERM" | "KILL" | "INT" | "STOP" | "CONT" => Ok(upper),
        _ => Err(format!(
            "Señal no permitida '{raw}'. Valores permitidos: TERM, KILL, INT, STOP, CONT"
        )),
    }
}

fn parse_nice_val(raw: &str, min_nice: i32, max_nice: i32) -> Result<i32, String> {
    let val = raw
        .trim()
        .parse::<i32>()
        .map_err(|_| format!("Valor nice inválido '{raw}'"))?;
    if !(min_nice..=max_nice).contains(&val) {
        return Err(format!(
            "--nice fuera de rango ({min_nice}..={max_nice}): {val}"
        ));
    }
    Ok(val)
}

fn parse_power_profile_val(raw: &str) -> Result<String, String> {
    let norm = raw.trim().to_ascii_lowercase();
    match norm.as_str() {
        "power-saver" | "balanced" | "performance" => Ok(norm),
        _ => Err(format!(
            "Perfil energético inválido '{raw}'. Valores permitidos: power-saver, balanced, performance"
        )),
    }
}

pub fn parse_monitor_args(args: &[String]) -> Result<MonitorCommand, String> {
    if args.is_empty() {
        return Ok(MonitorCommand::Snapshot {
            limit: DEFAULT_LIMIT,
            sort: MonitorSort::Cpu,
        });
    }

    let (sub, flag_start) = if args[0].starts_with('-') {
        ("snapshot", 0usize)
    } else {
        (args[0].as_str(), 1usize)
    };

    match sub {
        "help" | "--help" | "-h" => Ok(MonitorCommand::Help),
        "snapshot" | "snap" => {
            let mut limit = DEFAULT_LIMIT;
            let mut sort = MonitorSort::Cpu;
            let mut i = flag_start;
            while i < args.len() {
                let a = args[i].as_str();
                if a == "--help" || a == "-h" {
                    return Ok(MonitorCommand::Help);
                } else if a == "--json" {
                    i += 1;
                } else if a == "--limit" || a == "-n" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| format!("Falta un entero tras '{a}'"))?;
                    limit = parse_limit_val(val)?;
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--limit=") {
                    limit = parse_limit_val(val)?;
                    i += 1;
                } else if a == "--sort" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| "Falta el criterio tras '--sort'".to_string())?;
                    sort = MonitorSort::parse(val)?;
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--sort=") {
                    sort = MonitorSort::parse(val)?;
                    i += 1;
                } else {
                    return Err(format!("Argumento desconocido para monitor snapshot: '{a}'"));
                }
            }
            Ok(MonitorCommand::Snapshot { limit, sort })
        }
        "stream" | "watch" => {
            let mut interval_ms = DEFAULT_INTERVAL_MS;
            let mut limit = DEFAULT_LIMIT;
            let mut sort = MonitorSort::Cpu;
            let mut i = flag_start;
            while i < args.len() {
                let a = args[i].as_str();
                if a == "--help" || a == "-h" {
                    return Ok(MonitorCommand::Help);
                } else if a == "--json" {
                    i += 1;
                } else if a == "--interval-ms" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| "Falta un entero tras '--interval-ms'".to_string())?;
                    interval_ms = parse_interval_val(val)?;
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--interval-ms=") {
                    interval_ms = parse_interval_val(val)?;
                    i += 1;
                } else if a == "--limit" || a == "-n" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| format!("Falta un entero tras '{a}'"))?;
                    limit = parse_limit_val(val)?;
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--limit=") {
                    limit = parse_limit_val(val)?;
                    i += 1;
                } else if a == "--sort" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| "Falta el criterio tras '--sort'".to_string())?;
                    sort = MonitorSort::parse(val)?;
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--sort=") {
                    sort = MonitorSort::parse(val)?;
                    i += 1;
                } else {
                    return Err(format!("Argumento desconocido para monitor stream: '{a}'"));
                }
            }
            Ok(MonitorCommand::Stream {
                interval_ms,
                limit,
                sort,
            })
        }
        "signal" | "kill" => {
            let mut pid: Option<u32> = None;
            let mut sig: Option<String> = None;
            let mut i = flag_start;
            while i < args.len() {
                let a = args[i].as_str();
                if a == "--help" || a == "-h" {
                    return Ok(MonitorCommand::Help);
                } else if a == "--json" {
                    i += 1;
                } else if a == "--pid" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| "Falta un entero tras '--pid'".to_string())?;
                    let parsed = val
                        .parse::<u32>()
                        .map_err(|_| format!("PID inválido '{val}' tras '--pid'"))?;
                    pid = Some(parsed);
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--pid=") {
                    let parsed = val
                        .parse::<u32>()
                        .map_err(|_| format!("PID inválido '{val}' en '--pid='"))?;
                    pid = Some(parsed);
                    i += 1;
                } else if a == "--sig" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| "Falta la señal tras '--sig'".to_string())?;
                    sig = Some(parse_signal_name(val)?);
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--sig=") {
                    sig = Some(parse_signal_name(val)?);
                    i += 1;
                } else {
                    return Err(format!("Argumento desconocido para monitor signal: '{a}'"));
                }
            }
            let pid = pid.ok_or_else(|| {
                "Se requiere '--pid <u32>' en 'nimbo monitor signal'".to_string()
            })?;
            let sig = sig.ok_or_else(|| {
                "Se requiere '--sig <TERM|KILL|INT|STOP|CONT>' en 'nimbo monitor signal'"
                    .to_string()
            })?;
            Ok(MonitorCommand::Signal { pid, sig })
        }
        "optimize" | "opt" => {
            let mut action_str: Option<String> = None;
            let mut pid: Option<u32> = None;
            let mut nice_raw: Option<String> = None;
            let mut profile_raw: Option<String> = None;
            let mut i = flag_start;
            while i < args.len() {
                let a = args[i].as_str();
                if a == "--help" || a == "-h" {
                    return Ok(MonitorCommand::Help);
                } else if a == "--json" {
                    i += 1;
                } else if a == "--action" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| "Falta el valor tras '--action'".to_string())?;
                    action_str = Some(val.trim().to_ascii_lowercase());
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--action=") {
                    action_str = Some(val.trim().to_ascii_lowercase());
                    i += 1;
                } else if a == "--pid" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| "Falta un entero tras '--pid'".to_string())?;
                    let parsed = val
                        .parse::<u32>()
                        .map_err(|_| format!("PID inválido '{val}' tras '--pid'"))?;
                    pid = Some(parsed);
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--pid=") {
                    let parsed = val
                        .parse::<u32>()
                        .map_err(|_| format!("PID inválido '{val}' en '--pid='"))?;
                    pid = Some(parsed);
                    i += 1;
                } else if a == "--nice" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| "Falta un entero tras '--nice'".to_string())?;
                    nice_raw = Some(val.clone());
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--nice=") {
                    nice_raw = Some(val.to_string());
                    i += 1;
                } else if a == "--value" || a == "--profile" {
                    let val = args
                        .get(i + 1)
                        .ok_or_else(|| format!("Falta un valor tras '{a}'"))?;
                    profile_raw = Some(val.clone());
                    i += 2;
                } else if let Some(val) = a.strip_prefix("--value=").or_else(|| a.strip_prefix("--profile=")) {
                    profile_raw = Some(val.to_string());
                    i += 1;
                } else {
                    return Err(format!("Argumento desconocido para monitor optimize: '{a}'"));
                }
            }

            let action_norm = action_str.as_deref().unwrap_or("analyze");
            match action_norm {
                "analyze" => Ok(MonitorCommand::Optimize(OptimizeAction::Analyze)),
                "eco" => {
                    let pid = pid.ok_or_else(|| {
                        "Se requiere '--pid <u32>' para '--action eco'".to_string()
                    })?;
                    let nice = match nice_raw {
                        Some(ref r) => parse_nice_val(r, 1, 19)?,
                        None => 10,
                    };
                    Ok(MonitorCommand::Optimize(OptimizeAction::Eco { pid, nice }))
                }
                "restore" => {
                    let pid = pid.ok_or_else(|| {
                        "Se requiere '--pid <u32>' para '--action restore'".to_string()
                    })?;
                    let nice = match nice_raw {
                        Some(ref r) => parse_nice_val(r, -11, 19)?,
                        None => 0,
                    };
                    Ok(MonitorCommand::Optimize(OptimizeAction::Restore { pid, nice }))
                }
                "power-profile" | "power_profile" => {
                    let raw_prof = profile_raw.ok_or_else(|| {
                        "Se requiere '--value <power-saver|balanced|performance>' para '--action power-profile'"
                            .to_string()
                    })?;
                    let profile = parse_power_profile_val(&raw_prof)?;
                    Ok(MonitorCommand::Optimize(OptimizeAction::PowerProfile { profile }))
                }
                other => Err(format!(
                    "Acción de optimización desconocida '{other}'. Usa analyze, eco, restore o power-profile."
                )),
            }
        }
        other => Err(format!(
            "Subcomando de monitor desconocido: '{other}'. Usa snapshot, stream, signal u optimize."
        )),
    }
}

pub fn print_monitor_help() {
    println!("Subcomandos de nimbo monitor (alias: sysmon):");
    println!(
        "  nimbo monitor snapshot [--limit <10..300>] [--sort cpu|rss|pid|name] [--json]"
    );
    println!(
        "  nimbo monitor stream [--interval-ms <500..5000>] [--limit <10..300>] [--sort cpu|rss|pid|name]"
    );
    println!(
        "  nimbo monitor signal --pid <u32> --sig <TERM|KILL|INT|STOP|CONT>"
    );
    println!(
        "  nimbo monitor optimize [--action analyze|eco|restore|power-profile] [--pid <u32>] [--nice <-11..19>] [--value <power-saver|balanced|performance>] [--json]"
    );
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct ProcStatSample {
    pub total_all: u64,
    pub idle_all: u64,
    pub cores: Vec<(u64, u64)>,
}

pub fn parse_proc_stat(content: &str) -> Option<ProcStatSample> {
    let mut total_all = None;
    let mut idle_all = 0u64;
    let mut core_entries: Vec<(usize, u64, u64)> = Vec::new();

    for line in content.lines() {
        let mut parts = line.split_whitespace();
        let Some(label) = parts.next() else {
            continue;
        };
        if label == "cpu" {
            let vals: Vec<u64> = parts.filter_map(|p| p.parse::<u64>().ok()).collect();
            if vals.len() < 4 {
                return None;
            }
            let total: u64 = vals.iter().take(8).sum();
            let idle = vals[3].saturating_add(vals.get(4).copied().unwrap_or(0));
            total_all = Some(total);
            idle_all = idle;
        } else if let Some(rest) = label.strip_prefix("cpu")
            && !rest.is_empty()
            && rest.chars().all(|c| c.is_ascii_digit())
            && let Ok(core_idx) = rest.parse::<usize>()
        {
            let vals: Vec<u64> = parts.filter_map(|p| p.parse::<u64>().ok()).collect();
            if vals.len() >= 4 {
                let total: u64 = vals.iter().take(8).sum();
                let idle = vals[3].saturating_add(vals.get(4).copied().unwrap_or(0));
                core_entries.push((core_idx, total, idle));
            }
        }
    }

    let total_all = total_all?;
    core_entries.sort_by_key(|(idx, _, _)| *idx);
    let cores = core_entries
        .into_iter()
        .map(|(_, t, i)| (t, i))
        .collect();

    Some(ProcStatSample {
        total_all,
        idle_all,
        cores,
    })
}

pub fn compute_cpu_usage_pct(prev: (u64, u64), curr: (u64, u64)) -> f64 {
    if curr.0 <= prev.0 {
        return 0.0;
    }
    let dt = (curr.0 - prev.0) as f64;
    let didle = curr.1.saturating_sub(prev.1) as f64;
    let busy = (dt - didle).max(0.0);
    round1(((busy * 100.0) / dt).clamp(0.0, 100.0))
}

pub fn compute_per_core_pct(prev: &ProcStatSample, curr: &ProcStatSample) -> Vec<f64> {
    let n = prev.cores.len().min(curr.cores.len());
    let mut out = Vec::with_capacity(n);
    for i in 0..n {
        out.push(compute_cpu_usage_pct(prev.cores[i], curr.cores[i]));
    }
    out
}

pub fn is_whole_disk_name(name: &str) -> bool {
    if let Some(rest) = name.strip_prefix("nvme") {
        let Some((ctrl, ns)) = rest.split_once('n') else {
            return false;
        };
        return !ctrl.is_empty()
            && ctrl.chars().all(|c| c.is_ascii_digit())
            && !ns.is_empty()
            && ns.chars().all(|c| c.is_ascii_digit());
    }
    if let Some(rest) = name.strip_prefix("sd") {
        return (1..=2).contains(&rest.len()) && rest.chars().all(|c| c.is_ascii_lowercase());
    }
    if let Some(rest) = name.strip_prefix("vd") {
        return (1..=2).contains(&rest.len()) && rest.chars().all(|c| c.is_ascii_lowercase());
    }
    if let Some(rest) = name.strip_prefix("mmcblk") {
        return !rest.is_empty() && rest.chars().all(|c| c.is_ascii_digit());
    }
    false
}

pub fn parse_proc_diskstats(content: &str) -> (u64, u64) {
    let mut read_sectors = 0u64;
    let mut write_sectors = 0u64;
    for line in content.lines() {
        let cols: Vec<&str> = line.split_whitespace().collect();
        if cols.len() < 10 {
            continue;
        }
        let dev = cols[2];
        if !is_whole_disk_name(dev) {
            continue;
        }
        let r = cols[5].parse::<u64>().unwrap_or(0);
        let w = cols[9].parse::<u64>().unwrap_or(0);
        read_sectors = read_sectors.saturating_add(r);
        write_sectors = write_sectors.saturating_add(w);
    }
    (read_sectors, write_sectors)
}

#[derive(Debug, Clone, Default)]
pub struct NetSample {
    pub ifaces: BTreeMap<String, (u64, u64)>,
}

pub fn parse_proc_net_dev(content: &str) -> NetSample {
    let mut ifaces = BTreeMap::new();
    for line in content.lines().skip(2) {
        let Some((iface_raw, rest)) = line.split_once(':') else {
            continue;
        };
        let iface = iface_raw.trim();
        if iface.is_empty() || iface == "lo" {
            continue;
        }
        let cols: Vec<u64> = rest
            .split_whitespace()
            .filter_map(|v| v.parse::<u64>().ok())
            .collect();
        if cols.len() >= 9 {
            ifaces.insert(iface.to_string(), (cols[0], cols[8]));
        }
    }
    NetSample { ifaces }
}

fn is_iface_oper_up(iface: &str) -> bool {
    let path = Path::new("/sys/class/net").join(iface).join("operstate");
    fs::read_to_string(path)
        .map(|s| s.trim().eq_ignore_ascii_case("up"))
        .unwrap_or(false)
}

fn is_virtual_iface_name(iface: &str) -> bool {
    iface.starts_with("docker")
        || iface.starts_with("br-")
        || iface.starts_with("veth")
        || iface.starts_with("virbr")
        || iface.starts_with("tun")
        || iface.starts_with("tap")
}

fn compute_net_metrics(prev: &NetSample, curr: &NetSample, dt_secs: f64) -> (f64, f64, f64, f64, String) {
    let mut total_drx = 0u64;
    let mut total_dtx = 0u64;
    let mut total_rx = 0u64;
    let mut total_tx = 0u64;

    let mut best_up_phys: Option<(u64, u64, String)> = None;
    let mut best_up_any: Option<(u64, u64, String)> = None;
    let mut best_any: Option<(u64, u64, String)> = None;

    for (iface, &(rx1, tx1)) in &curr.ifaces {
        total_rx = total_rx.saturating_add(rx1);
        total_tx = total_tx.saturating_add(tx1);

        let (rx0, tx0) = prev.ifaces.get(iface).copied().unwrap_or((rx1, tx1));
        let drx = rx1.saturating_sub(rx0);
        let dtx = tx1.saturating_sub(tx0);
        total_drx = total_drx.saturating_add(drx);
        total_dtx = total_dtx.saturating_add(dtx);

        let delta_sum = drx.saturating_add(dtx);
        let total_sum = rx1.saturating_add(tx1);
        let cand = (delta_sum, total_sum, iface.clone());

        if best_any
            .as_ref()
            .is_none_or(|b| (cand.0, cand.1) > (b.0, b.1))
        {
            best_any = Some(cand.clone());
        }
        if is_iface_oper_up(iface) {
            if best_up_any
                .as_ref()
                .is_none_or(|b| (cand.0, cand.1) > (b.0, b.1))
            {
                best_up_any = Some(cand.clone());
            }
            if !is_virtual_iface_name(iface)
                && best_up_phys
                    .as_ref()
                    .is_none_or(|b| (cand.0, cand.1) > (b.0, b.1))
            {
                best_up_phys = Some(cand);
            }
        }
    }

    let active_iface = best_up_phys
        .or(best_up_any)
        .or(best_any)
        .map(|(_, _, name)| name)
        .unwrap_or_default();

    let rx_kibs = round1(((total_drx as f64) / 1024.0) / dt_secs);
    let tx_kibs = round1(((total_dtx as f64) / 1024.0) / dt_secs);
    let rx_total_mib = round1((total_rx as f64) / (1024.0 * 1024.0));
    let tx_total_mib = round1((total_tx as f64) / (1024.0 * 1024.0));

    (rx_kibs, tx_kibs, rx_total_mib, tx_total_mib, active_iface)
}

#[derive(Debug, Clone, Default)]
pub struct MemMetrics {
    pub mem_total_mib: u64,
    pub mem_used_mib: u64,
    pub mem_avail_mib: u64,
    pub mem_cached_mib: u64,
    pub mem_pct: f64,
    pub swap_total_mib: u64,
    pub swap_used_mib: u64,
    pub swap_pct: f64,
}

fn parse_meminfo_kib(val_rest: &str) -> u64 {
    val_rest
        .split_whitespace()
        .next()
        .and_then(|v| v.parse::<u64>().ok())
        .unwrap_or(0)
}

pub fn parse_proc_meminfo(content: &str) -> MemMetrics {
    let mut mem_total_kib = 0u64;
    let mut mem_free_kib = 0u64;
    let mut mem_avail_kib = 0u64;
    let mut has_avail = false;
    let mut buffers_kib = 0u64;
    let mut cached_kib = 0u64;
    let mut sreclaimable_kib = 0u64;
    let mut swap_total_kib = 0u64;
    let mut swap_free_kib = 0u64;

    for line in content.lines() {
        if let Some(rest) = line.strip_prefix("MemTotal:") {
            mem_total_kib = parse_meminfo_kib(rest);
        } else if let Some(rest) = line.strip_prefix("MemFree:") {
            mem_free_kib = parse_meminfo_kib(rest);
        } else if let Some(rest) = line.strip_prefix("MemAvailable:") {
            mem_avail_kib = parse_meminfo_kib(rest);
            has_avail = true;
        } else if let Some(rest) = line.strip_prefix("Buffers:") {
            buffers_kib = parse_meminfo_kib(rest);
        } else if let Some(rest) = line.strip_prefix("Cached:") {
            cached_kib = parse_meminfo_kib(rest);
        } else if let Some(rest) = line.strip_prefix("SReclaimable:") {
            sreclaimable_kib = parse_meminfo_kib(rest);
        } else if let Some(rest) = line.strip_prefix("SwapTotal:") {
            swap_total_kib = parse_meminfo_kib(rest);
        } else if let Some(rest) = line.strip_prefix("SwapFree:") {
            swap_free_kib = parse_meminfo_kib(rest);
        }
    }

    if !has_avail {
        mem_avail_kib = mem_free_kib
            .saturating_add(buffers_kib)
            .saturating_add(cached_kib);
    }

    let mem_total_mib = mem_total_kib / 1024;
    let mem_avail_mib = mem_avail_kib / 1024;
    let mem_used_mib = mem_total_mib.saturating_sub(mem_avail_mib);
    let mem_cached_mib = cached_kib
        .saturating_add(buffers_kib)
        .saturating_add(sreclaimable_kib)
        / 1024;
    let mem_pct = pct1(mem_used_mib as f64, mem_total_mib as f64);

    let swap_total_mib = swap_total_kib / 1024;
    let swap_used_mib = swap_total_kib.saturating_sub(swap_free_kib) / 1024;
    let swap_pct = pct1(swap_used_mib as f64, swap_total_mib as f64);

    MemMetrics {
        mem_total_mib,
        mem_used_mib,
        mem_avail_mib,
        mem_cached_mib,
        mem_pct,
        swap_total_mib,
        swap_used_mib,
        swap_pct,
    }
}

#[derive(Debug, Clone, PartialEq)]
pub struct DiskMount {
    pub mount: String,
    pub fs: String,
    pub total_gib: f64,
    pub used_gib: f64,
    pub pct: f64,
}

fn unescape_proc_mount_field(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len());
    let bytes = raw.as_bytes();
    let mut i = 0usize;
    while i < bytes.len() {
        if bytes[i] == b'\\' && i + 3 < bytes.len() {
            let oct = &raw[i + 1..i + 4];
            if let Ok(code) = u8::from_str_radix(oct, 8) {
                out.push(code as char);
                i += 4;
                continue;
            }
        }
        out.push(bytes[i] as char);
        i += 1;
    }
    out
}

pub fn parse_proc_mounts_fstypes(mounts_raw: &str) -> HashMap<String, String> {
    let mut map = HashMap::new();
    for line in mounts_raw.lines() {
        let mut cols = line.split_whitespace();
        let _dev = cols.next();
        let Some(mp_raw) = cols.next() else {
            continue;
        };
        let Some(fstype) = cols.next() else {
            continue;
        };
        map.insert(unescape_proc_mount_field(mp_raw), fstype.to_string());
    }
    map
}

fn is_excluded_fs(fs: &str) -> bool {
    matches!(
        fs,
        "tmpfs"
            | "devtmpfs"
            | "squashfs"
            | "efivarfs"
            | "overlay"
            | "proc"
            | "sysfs"
            | "devpts"
            | "cgroup"
            | "cgroup2"
            | "autofs"
            | "ramfs"
            | "securityfs"
            | "debugfs"
            | "tracefs"
            | "configfs"
            | "fusectl"
            | "pstore"
            | "bpf"
            | "mqueue"
            | "hugetlbfs"
            | "fuse.portal"
            | "fuse.gvfsd-fuse"
    )
}

pub fn parse_df_pk_output(df_raw: &str, mount_fs_map: &HashMap<String, String>) -> Vec<DiskMount> {
    let mut candidates: Vec<(String, DiskMount)> = Vec::new();
    for line in df_raw.lines().skip(1) {
        let cols: Vec<&str> = line.split_whitespace().collect();
        if cols.len() < 6 {
            continue;
        }
        let source = cols[0];
        let Ok(total_kib) = cols[1].parse::<u64>() else {
            continue;
        };
        let Ok(used_kib) = cols[2].parse::<u64>() else {
            continue;
        };
        if total_kib == 0 {
            continue;
        }
        let mount = cols[5..].join(" ");
        let fs = mount_fs_map
            .get(&mount)
            .cloned()
            .unwrap_or_else(|| "unknown".to_string());
        if is_excluded_fs(&fs) || is_excluded_fs(source) {
            continue;
        }
        let kib_per_gib = 1024.0 * 1024.0;
        let total_gib = round2((total_kib as f64) / kib_per_gib);
        let used_gib = round2((used_kib as f64) / kib_per_gib);
        let pct = pct1(used_kib as f64, total_kib as f64);
        candidates.push((
            source.to_string(),
            DiskMount {
                mount,
                fs,
                total_gib,
                used_gib,
                pct,
            },
        ));
    }

    // Prioriza `/` y rutas más cortas para deduplicar subvolúmenes Btrfs del mismo dispositivo físico.
    candidates.sort_by(|a, b| {
        let a_root = a.1.mount == "/";
        let b_root = b.1.mount == "/";
        b_root
            .cmp(&a_root)
            .then_with(|| a.1.mount.len().cmp(&b.1.mount.len()))
            .then_with(|| a.1.mount.cmp(&b.1.mount))
    });

    let mut seen_dev_sources = HashMap::<String, ()>::new();
    let mut disks = Vec::new();
    for (source, item) in candidates {
        if source.starts_with("/dev/") && seen_dev_sources.insert(source, ()).is_some() {
            continue;
        }
        disks.push(item);
    }
    disks
}

fn read_disks_df() -> Vec<DiskMount> {
    let Ok(out) = Command::new("df")
        .args(["-P", "-k"])
        .env("LC_ALL", "C")
        .output()
    else {
        return Vec::new();
    };
    if !out.status.success() {
        return Vec::new();
    }
    let mounts_raw = fs::read_to_string("/proc/mounts").unwrap_or_default();
    let fs_map = parse_proc_mounts_fstypes(&mounts_raw);
    let df_raw = String::from_utf8_lossy(&out.stdout);
    parse_df_pk_output(&df_raw, &fs_map)
}

#[derive(Debug, Clone, PartialEq)]
pub struct ProcStatPid {
    pub pid: u32,
    pub name: String,
    pub state: String,
    pub utime: u64,
    pub stime: u64,
    pub nice: i32,
    pub threads: u32,
    pub starttime: u64,
}

pub fn parse_proc_pid_stat(pid: u32, raw: &str) -> Option<ProcStatPid> {
    let lparen = raw.find('(')?;
    let rparen = raw.rfind(')')?;
    if rparen <= lparen {
        return None;
    }
    let name = raw[lparen + 1..rparen].to_string();
    let after = raw.get(rparen + 1..)?.trim_start();
    let cols: Vec<&str> = after.split_whitespace().collect();
    if cols.len() <= 19 {
        return None;
    }
    let state = cols[0].to_string();
    let utime = cols[11].parse::<u64>().ok()?;
    let stime = cols[12].parse::<u64>().ok()?;
    let nice = cols[16].parse::<i32>().unwrap_or(0).clamp(-20, 19);
    let threads = cols[17].parse::<u32>().unwrap_or(1).max(1);
    let starttime = cols[19].parse::<u64>().ok()?;

    Some(ProcStatPid {
        pid,
        name,
        state,
        utime,
        stime,
        nice,
        threads,
        starttime,
    })
}

#[derive(Debug, Clone, Default)]
pub struct ProcStatusMetrics {
    pub real_uid: Option<u32>,
    pub rss_kib: u64,
    pub vm_rss_kib: u64,
}

fn parse_first_u64_field(rest: &str) -> u64 {
    rest.split_whitespace()
        .next()
        .and_then(|v| v.parse::<u64>().ok())
        .unwrap_or(0)
}

pub fn parse_proc_status_metrics(content: &str) -> ProcStatusMetrics {
    let mut out = ProcStatusMetrics::default();
    let mut rss_anon = 0u64;
    let mut rss_shmem = 0u64;
    let mut has_rss_parts = false;

    for line in content.lines() {
        if let Some(rest) = line.strip_prefix("Uid:") {
            out.real_uid = rest
                .split_whitespace()
                .next()
                .and_then(|v| v.parse::<u32>().ok());
        } else if let Some(rest) = line.strip_prefix("VmRSS:") {
            out.vm_rss_kib = parse_first_u64_field(rest);
        } else if let Some(rest) = line.strip_prefix("RssAnon:") {
            rss_anon = parse_first_u64_field(rest);
            has_rss_parts = true;
        } else if let Some(rest) = line.strip_prefix("RssShmem:") {
            rss_shmem = parse_first_u64_field(rest);
            has_rss_parts = true;
        }
    }

    out.rss_kib = if has_rss_parts {
        rss_anon.saturating_add(rss_shmem)
    } else {
        out.vm_rss_kib
    };
    out
}

fn read_self_real_uid(proc_root: &Path) -> Option<u32> {
    let raw = fs::read_to_string(proc_root.join("self/status")).ok()?;
    parse_proc_status_metrics(&raw).real_uid
}

pub fn is_protected_process_name(name: &str) -> bool {
    let trimmed = name.trim();
    trimmed.eq_ignore_ascii_case("Hyprland")
        || trimmed.eq_ignore_ascii_case("quickshell")
        || trimmed.eq_ignore_ascii_case("qs")
        || trimmed.eq_ignore_ascii_case("systemd")
}

/// Procesos críticos de la sesión (compositor, shell, audio, dbus y portales) que nunca
/// deben recibir sugerencias automáticas ni ajuste de prioridad en modo eco.
pub fn is_session_critical_process_name(name: &str) -> bool {
    if is_protected_process_name(name) {
        return true;
    }
    let trimmed = name.trim();
    const SESSION_CRITICAL: &[&str] = &[
        "nimbo",
        "pipewire",
        "pipewire-pulse",
        "wireplumber",
        "pulseaudio",
        "dbus-daemon",
        "dbus-broker",
        "dbus-broker-launch",
        "xdg-desktop-portal",
        "xdg-desktop-portal-hyprland",
        "xdg-desktop-portal-gtk",
        "xdg-permission-store",
        "xdg-document-portal",
        "awww-daemon",
        "swww-daemon",
        "hypridle",
        "hyprlock",
        "hyprpaper",
        "wl-paste",
        "cliphist",
        "polkit-gnome-authentication-agent-1",
        "hyprpolkitagent",
        "ssh-agent",
        "gpg-agent",
        "gnome-keyring-daemon",
        "kwalletd6",
    ];
    SESSION_CRITICAL
        .iter()
        .any(|crit| trimmed.eq_ignore_ascii_case(crit))
}

fn scan_proc_cpu_ticks() -> HashMap<(u32, u64), u64> {
    let mut map = HashMap::new();
    let Ok(entries) = fs::read_dir("/proc") else {
        return map;
    };
    for entry in entries.flatten() {
        let fname = entry.file_name();
        let Some(pid_str) = fname.to_str() else {
            continue;
        };
        let Ok(pid) = pid_str.parse::<u32>() else {
            continue;
        };
        if let Ok(raw) = fs::read_to_string(entry.path().join("stat"))
            && let Some(st) = parse_proc_pid_stat(pid, &raw)
        {
            map.insert((pid, st.starttime), st.utime.saturating_add(st.stime));
        }
    }
    map
}

#[derive(Debug, Clone)]
pub struct ProcessEntry {
    pub pid: u32,
    pub name: String,
    pub cmdline: String,
    pub state: String,
    pub nice: i32,
    pub threads: u32,
    pub cpu_pct: f64,
    pub rss_mib: f64,
    pub vm_rss_mib: f64,
    pub mine: bool,
    pub protected: bool,
}

fn scan_processes(
    prev_ticks: &HashMap<(u32, u64), u64>,
    dt_stat_total: u64,
    self_uid: Option<u32>,
    self_pid: u32,
) -> (usize, usize, Vec<ProcessEntry>, HashMap<(u32, u64), u64>) {
    let mut entries_out = Vec::new();
    let mut next_ticks = HashMap::new();
    let mut total_processes = 0usize;
    let mut running_processes = 0usize;

    let Ok(proc_entries) = fs::read_dir("/proc") else {
        return (0, 0, entries_out, next_ticks);
    };

    for entry in proc_entries.flatten() {
        let fname = entry.file_name();
        let Some(pid_str) = fname.to_str() else {
            continue;
        };
        let Ok(pid) = pid_str.parse::<u32>() else {
            continue;
        };
        let proc_dir = entry.path();
        let Ok(stat_raw) = fs::read_to_string(proc_dir.join("stat")) else {
            continue;
        };
        let Some(st) = parse_proc_pid_stat(pid, &stat_raw) else {
            continue;
        };

        total_processes += 1;
        if st.state == "R" {
            running_processes += 1;
        }

        let ticks_now = st.utime.saturating_add(st.stime);
        next_ticks.insert((pid, st.starttime), ticks_now);

        let cpu_pct = if dt_stat_total > 0
            && let Some(&ticks_prev) = prev_ticks.get(&(pid, st.starttime))
        {
            let dproc = ticks_now.saturating_sub(ticks_prev);
            round1(((dproc as f64) * 100.0 / (dt_stat_total as f64)).clamp(0.0, 100.0))
        } else {
            0.0
        };

        let status_raw = fs::read_to_string(proc_dir.join("status")).unwrap_or_default();
        let status = parse_proc_status_metrics(&status_raw);
        let cmdline_raw = fs::read(proc_dir.join("cmdline")).unwrap_or_default();
        let cmdline = cmdline_raw
            .split(|b| *b == 0)
            .filter(|s| !s.is_empty())
            .map(|s| String::from_utf8_lossy(s).into_owned())
            .collect::<Vec<_>>()
            .join(" ");

        let mine = match (self_uid, status.real_uid) {
            (Some(su), Some(pu)) => su == pu,
            _ => false,
        };
        let protected = pid <= 1 || pid == self_pid || is_protected_process_name(&st.name);

        entries_out.push(ProcessEntry {
            pid,
            name: st.name,
            cmdline,
            state: st.state,
            nice: st.nice,
            threads: st.threads,
            cpu_pct,
            rss_mib: round1((status.rss_kib as f64) / 1024.0),
            vm_rss_mib: round1((status.vm_rss_kib as f64) / 1024.0),
            mine,
            protected,
        });
    }

    (total_processes, running_processes, entries_out, next_ticks)
}

fn sort_and_truncate_processes(
    procs: &mut Vec<ProcessEntry>,
    sort: MonitorSort,
    limit: usize,
) {
    procs.sort_by(|a, b| match sort {
        MonitorSort::Cpu => b
            .cpu_pct
            .total_cmp(&a.cpu_pct)
            .then_with(|| b.rss_mib.total_cmp(&a.rss_mib))
            .then_with(|| a.pid.cmp(&b.pid)),
        MonitorSort::Rss => b
            .rss_mib
            .total_cmp(&a.rss_mib)
            .then_with(|| b.vm_rss_mib.total_cmp(&a.vm_rss_mib))
            .then_with(|| b.cpu_pct.total_cmp(&a.cpu_pct))
            .then_with(|| a.pid.cmp(&b.pid)),
        MonitorSort::Pid => a.pid.cmp(&b.pid),
        MonitorSort::Name => a
            .name
            .to_ascii_lowercase()
            .cmp(&b.name.to_ascii_lowercase())
            .then_with(|| a.pid.cmp(&b.pid)),
    });
    procs.truncate(limit);
}

fn read_u64(path: &Path) -> Option<u64> {
    fs::read_to_string(path).ok()?.trim().parse::<u64>().ok()
}

fn read_cpu_freq_mhz(cpu_threads: u32) -> f64 {
    let mut sum_khz = 0.0f64;
    let mut count = 0u32;
    let base = Path::new("/sys/devices/system/cpu");
    for idx in 0..cpu_threads.max(1) {
        let freq_path = base.join(format!("cpu{idx}/cpufreq/scaling_cur_freq"));
        if let Some(khz) = read_u64(&freq_path) {
            sum_khz += khz as f64;
            count += 1;
        }
    }
    if count > 0 {
        return round1((sum_khz / (count as f64)) / 1000.0);
    }

    if let Ok(cpuinfo) = fs::read_to_string("/proc/cpuinfo") {
        let mut sum_mhz = 0.0f64;
        let mut n = 0u32;
        for line in cpuinfo.lines() {
            if line.starts_with("cpu MHz")
                && let Some((_, val)) = line.split_once(':')
                && let Ok(mhz) = val.trim().parse::<f64>()
                && mhz.is_finite()
            {
                sum_mhz += mhz;
                n += 1;
            }
        }
        if n > 0 {
            return round1(sum_mhz / (n as f64));
        }
    }
    0.0
}

fn read_load_avg() -> [f64; 3] {
    let Ok(raw) = fs::read_to_string("/proc/loadavg") else {
        return [0.0, 0.0, 0.0];
    };
    let mut cols = raw.split_whitespace();
    let l1 = cols.next().and_then(|s| s.parse::<f64>().ok()).unwrap_or(0.0);
    let l5 = cols.next().and_then(|s| s.parse::<f64>().ok()).unwrap_or(0.0);
    let l15 = cols.next().and_then(|s| s.parse::<f64>().ok()).unwrap_or(0.0);
    [round2(l1), round2(l5), round2(l15)]
}

fn read_uptime_secs() -> u64 {
    let Ok(raw) = fs::read_to_string("/proc/uptime") else {
        return 0;
    };
    raw.split_whitespace()
        .next()
        .and_then(|s| s.parse::<f64>().ok())
        .filter(|v| v.is_finite() && *v >= 0.0)
        .map(|v| v.trunc() as u64)
        .unwrap_or(0)
}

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

fn is_hwmon_device_suspended(hwmon_path: &Path) -> bool {
    let status_path = hwmon_path.join("device/power/runtime_status");
    let Ok(status) = fs::read_to_string(status_path) else {
        return false;
    };
    status.trim().to_ascii_lowercase().starts_with("suspended")
}

struct HwmonReadings {
    cpu_temp_c: Option<f64>,
    gpu_temp_c: Option<f64>,
    nvme_temp_c: Option<f64>,
    package_power_watts: Option<f64>,
    fans: Vec<(String, u64)>,
}

fn read_hwmon_readings() -> HwmonReadings {
    let mut cpu_temp_c = None;
    let mut gpu_temp_c = None;
    let mut nvme_temp_c = None;
    let mut best_hwmon_power: Option<(u8, f64)> = None;
    let mut fans = Vec::new();

    if let Ok(entries) = fs::read_dir("/sys/class/hwmon") {
        let mut sorted: Vec<_> = entries.flatten().collect();
        sorted.sort_by_key(|a| a.file_name());

        for entry in sorted {
            let path = entry.path();
            if is_hwmon_device_suspended(&path) && !is_hwmon_igpu(&path) {
                continue;
            }
            let chip_name = fs::read_to_string(path.join("name"))
                .unwrap_or_default()
                .trim()
                .to_string();

            for idx in 1..=6 {
                if let Some(rpm) = read_u64(&path.join(format!("fan{idx}_input"))) {
                    fans.push((format!("{chip_name}:fan{idx}"), rpm));
                }
            }

            if let Some(prio) = hwmon_package_power_priority(&chip_name, is_hwmon_igpu(&path)) {
                let pfile = if path.join("power1_average").exists() {
                    path.join("power1_average")
                } else {
                    path.join("power1_input")
                };
                if let Some(uw) = read_u64(&pfile)
                    && uw > 0
                {
                    let watts = round2((uw as f64) / 1_000_000.0);
                    if best_hwmon_power.is_none_or(|(best_p, _)| prio > best_p) {
                        best_hwmon_power = Some((prio, watts));
                    }
                }
            }

            if let Some(mc) = read_u64(&path.join("temp1_input")) {
                let temp_c = round1((mc as f64) / 1000.0);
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
                } else if chip_name.contains("acpitz") && cpu_temp_c.is_none() {
                    cpu_temp_c = Some(temp_c);
                }
            }
        }
    }

    fans.sort_by(|a, b| a.0.cmp(&b.0));

    HwmonReadings {
        cpu_temp_c,
        gpu_temp_c,
        nvme_temp_c,
        package_power_watts: best_hwmon_power.map(|(_, w)| w),
        fans,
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
    Some(round2((delta_uj as f64 / 1_000_000.0) / dt_secs))
}

#[derive(Debug, Clone)]
struct StaticGpuTopology {
    igpu_model: String,
    primary_dev_dir: Option<PathBuf>,
    dgpu_name: String,
    secondary_dev_dir: Option<PathBuf>,
    secondary_vendor: String,
}

fn build_static_gpu_topology() -> StaticGpuTopology {
    let topo = resolve_gpu_topology();
    let primary = topo.primary();
    let secondary = topo.secondary();

    let igpu_model = primary
        .map(|p| p.model.clone())
        .unwrap_or_else(|| "Sin GPU detectada".to_string());
    let primary_dev_dir = primary
        .map(|p| Path::new("/sys/class/drm").join(&p.card_name).join("device"));

    let dgpu_name = secondary
        .map(|s| s.model.clone())
        .unwrap_or_else(|| SINGLE_GPU_DGPU_LABEL.to_string());
    let secondary_dev_dir = secondary
        .map(|s| Path::new("/sys/class/drm").join(&s.card_name).join("device"));
    let secondary_vendor = secondary.map(|s| s.vendor.clone()).unwrap_or_default();

    StaticGpuTopology {
        igpu_model,
        primary_dev_dir,
        dgpu_name,
        secondary_dev_dir,
        secondary_vendor,
    }
}

fn read_cached_dgpu_vram() -> Option<u64> {
    let xdg = std::env::var("XDG_RUNTIME_DIR").ok()?;
    if xdg.trim().is_empty() {
        return None;
    }
    let path = PathBuf::from(xdg).join("nimbo-dgpu-vram.cache");
    read_u64(&path).filter(|&v| v > 0)
}

fn read_card_runtime_status(dev_dir: &Path) -> String {
    fs::read_to_string(dev_dir.join("power/runtime_status"))
        .unwrap_or_else(|_| "active".to_string())
        .trim()
        .to_string()
}

fn read_igpu_usage_pct(primary_dev_dir: Option<&Path>) -> u32 {
    let Some(dev_dir) = primary_dev_dir else {
        return 0;
    };
    let status = read_card_runtime_status(dev_dir);
    if status.to_ascii_lowercase().starts_with("suspended") {
        return 0;
    }
    read_u64(&dev_dir.join("gpu_busy_percent"))
        .map(|v| (v as u32).min(100))
        .unwrap_or(0)
}

struct DgpuSample {
    present: bool,
    name: String,
    power_state: String,
    usage_pct: u32,
    temp_c: Option<f64>,
    vram_used_mib: u64,
    vram_total_mib: Option<u64>,
    power_watts: Option<f64>,
}

fn read_dgpu_sample(topo: &StaticGpuTopology) -> DgpuSample {
    let Some(ref dev_dir) = topo.secondary_dev_dir else {
        return DgpuSample {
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

    let runtime_status = read_card_runtime_status(dev_dir);
    let cached_vram = read_cached_dgpu_vram();

    // Jamás leer registros MMIO ni invocar nvidia-smi cuando la dGPU está en D3cold ("suspended")
    if runtime_status.to_ascii_lowercase().starts_with("suspended") {
        return DgpuSample {
            present: true,
            name: topo.dgpu_name.clone(),
            power_state: "Suspendida (D3cold)".to_string(),
            usage_pct: 0,
            temp_c: None,
            vram_used_mib: 0,
            vram_total_mib: cached_vram,
            power_watts: Some(0.0),
        };
    }

    if topo.secondary_vendor == "0x10de"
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
                let name = if cols[0].is_empty() {
                    topo.dgpu_name.clone()
                } else {
                    cols[0].to_string()
                };
                let usage_pct = cols[1].parse::<u32>().unwrap_or(0).min(100);
                let vram_used_mib = cols[2].parse::<u64>().unwrap_or(0);
                let vram_total_mib = cols[3].parse::<u64>().ok().filter(|&v| v > 0).or(cached_vram);
                let temp_c = cols[4].parse::<f64>().ok().filter(|v| v.is_finite()).map(round1);
                let power_watts = cols[5].parse::<f64>().ok().filter(|v| v.is_finite()).map(round2);
                return DgpuSample {
                    present: true,
                    name,
                    power_state: "Activa".to_string(),
                    usage_pct,
                    temp_c,
                    vram_used_mib,
                    vram_total_mib,
                    power_watts,
                };
            }
        }
    }

    let usage_pct = read_u64(&dev_dir.join("gpu_busy_percent"))
        .map(|v| (v as u32).min(100))
        .unwrap_or(0);
    let vram_used_mib = read_u64(&dev_dir.join("mem_info_vram_used"))
        .map(|b| b / (1024 * 1024))
        .unwrap_or(0);
    let vram_total_mib = read_u64(&dev_dir.join("mem_info_vram_total"))
        .map(|b| b / (1024 * 1024))
        .filter(|&v| v > 0)
        .or(cached_vram);

    let (temp_c, power_watts) = read_active_dgpu_hwmon(dev_dir);

    DgpuSample {
        present: true,
        name: topo.dgpu_name.clone(),
        power_state: runtime_status,
        usage_pct,
        temp_c,
        vram_used_mib,
        vram_total_mib,
        power_watts,
    }
}

fn read_active_dgpu_hwmon(dev_dir: &Path) -> (Option<f64>, Option<f64>) {
    let Ok(entries) = fs::read_dir(dev_dir.join("hwmon")) else {
        return (None, None);
    };
    for entry in entries.flatten() {
        let p = entry.path();
        let temp = read_u64(&p.join("temp1_input")).map(|mc| round1((mc as f64) / 1000.0));
        let power_file = if p.join("power1_average").exists() {
            p.join("power1_average")
        } else {
            p.join("power1_input")
        };
        let watts = read_u64(&power_file)
            .filter(|&uw| uw > 0)
            .map(|uw| round2((uw as f64) / 1_000_000.0));
        if temp.is_some() || watts.is_some() {
            return (temp, watts);
        }
    }
    (None, None)
}

#[derive(Debug, Clone, Default, PartialEq)]
pub struct PsiWindow {
    pub some_avg10: f64,
    pub some_avg60: f64,
    pub full_avg10: f64,
    pub full_avg60: f64,
}

#[derive(Debug, Clone, Default, PartialEq)]
pub struct PsiSnapshot {
    pub supported: bool,
    pub cpu: PsiWindow,
    pub memory: PsiWindow,
    pub io: PsiWindow,
}

fn parse_psi_kv_line(line: &str) -> Option<(f64, f64)> {
    let mut avg10: Option<f64> = None;
    let mut avg60: Option<f64> = None;
    for tok in line.split_whitespace().skip(1) {
        if let Some(raw) = tok.strip_prefix("avg10=")
            && let Ok(v) = raw.parse::<f64>()
            && v.is_finite()
            && v >= 0.0
        {
            avg10 = Some(round2(v));
        } else if let Some(raw) = tok.strip_prefix("avg60=")
            && let Ok(v) = raw.parse::<f64>()
            && v.is_finite()
            && v >= 0.0
        {
            avg60 = Some(round2(v));
        }
    }
    Some((avg10?, avg60?))
}

pub fn parse_psi_file(content: &str) -> Option<PsiWindow> {
    let mut win = PsiWindow::default();
    let mut has_some = false;
    for line in content.lines() {
        let trimmed = line.trim();
        if trimmed.starts_with("some ")
            && let Some((a10, a60)) = parse_psi_kv_line(trimmed)
        {
            win.some_avg10 = a10;
            win.some_avg60 = a60;
            has_some = true;
        } else if trimmed.starts_with("full ")
            && let Some((a10, a60)) = parse_psi_kv_line(trimmed)
        {
            win.full_avg10 = a10;
            win.full_avg60 = a60;
        }
    }
    if has_some { Some(win) } else { None }
}

pub fn read_psi_snapshot_from(proc_root: &Path) -> PsiSnapshot {
    let pressure_dir = proc_root.join("pressure");
    let cpu = fs::read_to_string(pressure_dir.join("cpu"))
        .ok()
        .and_then(|s| parse_psi_file(&s));
    let memory = fs::read_to_string(pressure_dir.join("memory"))
        .ok()
        .and_then(|s| parse_psi_file(&s));
    let io = fs::read_to_string(pressure_dir.join("io"))
        .ok()
        .and_then(|s| parse_psi_file(&s));

    let supported = cpu.is_some() || memory.is_some() || io.is_some();
    PsiSnapshot {
        supported,
        cpu: cpu.unwrap_or_default(),
        memory: memory.unwrap_or_default(),
        io: io.unwrap_or_default(),
    }
}

pub fn read_active_power_profile_from(acpi_profile_path: &Path, epp_path: &Path) -> String {
    if let Ok(raw) = fs::read_to_string(acpi_profile_path) {
        let norm = raw.trim().to_ascii_lowercase();
        match norm.as_str() {
            "low-power" | "quiet" | "power-saver" => return "power-saver".to_string(),
            "balanced" | "balanced-performance" => return "balanced".to_string(),
            "performance" => return "performance".to_string(),
            _ => {}
        }
    }
    if let Ok(raw) = fs::read_to_string(epp_path) {
        let norm = raw.trim().to_ascii_lowercase();
        match norm.as_str() {
            "power" => return "power-saver".to_string(),
            "performance" => return "performance".to_string(),
            "balance_performance" | "balance_power" => return "balanced".to_string(),
            _ => {}
        }
    }
    "unknown".to_string()
}

fn read_live_power_profile() -> String {
    read_active_power_profile_from(
        Path::new("/sys/firmware/acpi/platform_profile"),
        Path::new("/sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference"),
    )
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SmartSuggestion {
    pub id: String,
    pub severity: String,
    pub category: String,
    pub title: String,
    pub detail: String,
    pub impact: String,
    pub action: String,
    pub pid: u32,
    pub proc_name: String,
    pub target_value: String,
    pub prev_nice: i32,
    pub optional: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct HealthAssessment {
    pub health_score: u8,
    pub pressure_state: String,
    pub bottleneck: String,
    pub suggestions: Vec<SmartSuggestion>,
}

fn is_eco_eligible(p: &ProcessEntry) -> bool {
    p.mine
        && !p.protected
        && !is_session_critical_process_name(&p.name)
        && p.state != "T"
}

pub fn evaluate_health_and_suggestions(
    psi: &PsiSnapshot,
    cpu_usage_pct: f64,
    cpu_temp_c: Option<f64>,
    mem_pct: f64,
    swap_pct: f64,
    power_profile: &str,
    all_procs: &[ProcessEntry],
) -> HealthAssessment {
    let pen_cpu = (psi.cpu.some_avg10 * 1.1).min(35.0);
    let pen_mem = (psi.memory.some_avg10 * 2.2 + psi.memory.full_avg10 * 4.5).min(45.0);
    let pen_io = (psi.io.some_avg10 * 1.3 + psi.io.full_avg10 * 2.5).min(30.0);
    let pen_ram = if mem_pct > 80.0 {
        ((mem_pct - 80.0) * 1.2).min(20.0)
    } else {
        0.0
    };
    let pen_swap = if swap_pct > 40.0 {
        ((swap_pct - 40.0) * 0.3).min(10.0)
    } else {
        0.0
    };
    let pen_temp = match cpu_temp_c {
        Some(t) if t >= 82.0 => ((t - 82.0) * 1.5).min(20.0),
        _ => 0.0,
    };

    let total_penalty = pen_cpu + pen_mem + pen_io + pen_ram + pen_swap + pen_temp;
    let health_score = (100.0 - total_penalty).round().clamp(5.0, 100.0) as u8;

    let temp_val = cpu_temp_c.unwrap_or(0.0);
    let pressure_state = if psi.memory.full_avg10 >= 2.0
        || psi.memory.some_avg10 >= 10.0
        || psi.io.full_avg10 >= 12.0
        || psi.cpu.some_avg10 >= 25.0
        || mem_pct >= 92.0
        || temp_val >= 90.0
    {
        "critical"
    } else if psi.memory.some_avg10 >= 1.5
        || psi.io.some_avg10 >= 5.0
        || psi.cpu.some_avg10 >= 8.0
        || mem_pct >= 82.0
        || swap_pct >= 35.0
        || temp_val >= 82.0
    {
        "elevated"
    } else {
        "optimal"
    };

    let bottleneck = if pressure_state == "optimal" {
        "none"
    } else {
        let mem_score = psi.memory.some_avg10 * 2.2 + psi.memory.full_avg10 * 4.5 + pen_ram;
        let io_score = psi.io.some_avg10 * 1.3 + psi.io.full_avg10 * 2.5;
        let cpu_score = psi.cpu.some_avg10 * 1.1;
        let therm_score = pen_temp * 1.4;
        if mem_score >= io_score && mem_score >= cpu_score && mem_score >= therm_score && mem_score > 0.0 {
            "memory"
        } else if io_score >= cpu_score && io_score >= therm_score && io_score > 0.0 {
            "io"
        } else if therm_score > cpu_score && therm_score > 0.0 {
            "thermal"
        } else {
            "cpu"
        }
    };

    let mut suggestions = Vec::new();
    let mut used_pids: Vec<u32> = Vec::new();

    // 1. Perfil energético vs carga/temperatura
    if (psi.cpu.some_avg10 >= 10.0 || cpu_usage_pct >= 75.0)
        && power_profile == "power-saver"
        && temp_val < 82.0
    {
        suggestions.push(SmartSuggestion {
            id: "profile:balanced".to_string(),
            severity: "warn".to_string(),
            category: "power".to_string(),
            title: "Perfil Ahorro limita el silicio bajo demanda alta".to_string(),
            detail: format!(
                "PSI CPU {:.2}% (carga {:.1}%) con amd_pstate en power-saver.",
                psi.cpu.some_avg10, cpu_usage_pct
            ),
            impact: "Subir a Equilibrado libera frecuencia sin perder eficiencia".to_string(),
            action: "power-profile".to_string(),
            pid: 0,
            proc_name: "amd_pstate".to_string(),
            target_value: "balanced".to_string(),
            prev_nice: 0,
            optional: false,
        });
    } else if temp_val >= 85.0 && power_profile == "performance" {
        suggestions.push(SmartSuggestion {
            id: "profile:balanced-therm".to_string(),
            severity: "warn".to_string(),
            category: "thermal".to_string(),
            title: "Temperatura elevada en perfil Rendimiento".to_string(),
            detail: format!("CPU a {:.1} °C con amd_pstate en performance.", temp_val),
            impact: "Cambiar a Equilibrado reduce calor y ruido de ventiladores".to_string(),
            action: "power-profile".to_string(),
            pid: 0,
            proc_name: "amd_pstate".to_string(),
            target_value: "balanced".to_string(),
            prev_nice: 0,
            optional: false,
        });
    }

    // 2. Procesos intensivos en CPU/E/S sin atenuar (top 3)
    let mut eco_candidates: Vec<&ProcessEntry> = all_procs
        .iter()
        .filter(|p| {
            is_eco_eligible(p)
                && p.nice <= 4
                && (p.cpu_pct >= 18.0 || (psi.cpu.some_avg10 >= 6.0 && p.cpu_pct >= 8.0))
        })
        .collect();
    eco_candidates.sort_by(|a, b| {
        b.cpu_pct
            .total_cmp(&a.cpu_pct)
            .then_with(|| a.pid.cmp(&b.pid))
    });
    for p in eco_candidates.into_iter().take(3) {
        used_pids.push(p.pid);
        let sev = if p.cpu_pct >= 45.0 || psi.cpu.some_avg10 >= 20.0 {
            "critical"
        } else {
            "warn"
        };
        suggestions.push(SmartSuggestion {
            id: format!("eco:{}", p.pid),
            severity: sev.to_string(),
            category: if psi.io.some_avg10 >= 5.0 { "io" } else { "cpu" }.to_string(),
            title: format!("Atenuar {} en segundo plano", p.name),
            detail: format!(
                "PID {} consume {:.1}% CPU ({:.1} MiB RSS, nice {}).",
                p.pid, p.cpu_pct, p.rss_mib, p.nice
            ),
            impact: "Aplicar nice +10 e ionice idle preserva fluidez de interfaz".to_string(),
            action: "eco".to_string(),
            pid: p.pid,
            proc_name: p.name.clone(),
            target_value: "10".to_string(),
            prev_nice: p.nice,
            optional: false,
        });
    }

    // 3. Presión de memoria activa: procesos inactivos pesados (top 2)
    if psi.memory.some_avg10 >= 1.5 || mem_pct >= 84.0 {
        let mut mem_candidates: Vec<&ProcessEntry> = all_procs
            .iter()
            .filter(|p| {
                is_eco_eligible(p)
                    && !used_pids.contains(&p.pid)
                    && p.rss_mib >= 700.0
                    && p.cpu_pct < 2.0
            })
            .collect();
        mem_candidates.sort_by(|a, b| {
            b.rss_mib
                .total_cmp(&a.rss_mib)
                .then_with(|| a.pid.cmp(&b.pid))
        });
        for p in mem_candidates.into_iter().take(2) {
            used_pids.push(p.pid);
            let sev = if mem_pct >= 92.0 || psi.memory.full_avg10 >= 2.0 {
                "critical"
            } else {
                "warn"
            };
            suggestions.push(SmartSuggestion {
                id: format!("term:{}", p.pid),
                severity: sev.to_string(),
                category: "memory".to_string(),
                title: format!("Liberar memoria inactiva ({})", p.name),
                detail: format!(
                    "PID {} retiene {:.0} MiB RSS con {:.1}% CPU bajo presión de RAM.",
                    p.pid, p.rss_mib, p.cpu_pct
                ),
                impact: format!("Terminar limpiamente libera ~{:.0} MiB RSS privado", p.rss_mib),
                action: "term".to_string(),
                pid: p.pid,
                proc_name: p.name.clone(),
                target_value: "TERM".to_string(),
                prev_nice: p.nice,
                optional: false,
            });
        }
    }

    // 4. Procesos propios pausados con SIGSTOP (top 2)
    let mut stopped_candidates: Vec<&ProcessEntry> = all_procs
        .iter()
        .filter(|p| p.mine && !p.protected && p.state == "T" && !used_pids.contains(&p.pid))
        .collect();
    stopped_candidates.sort_by(|a, b| {
        b.rss_mib
            .total_cmp(&a.rss_mib)
            .then_with(|| a.pid.cmp(&b.pid))
    });
    for p in stopped_candidates.into_iter().take(2) {
        used_pids.push(p.pid);
        suggestions.push(SmartSuggestion {
            id: format!("resume:{}", p.pid),
            severity: "info".to_string(),
            category: "cpu".to_string(),
            title: format!("Proceso en pausa (SIGSTOP): {}", p.name),
            detail: format!("PID {} permanece suspendido ({:.1} MiB RSS).", p.pid, p.rss_mib),
            impact: "Reanudar (CONT) y restaurar prioridad por defecto".to_string(),
            action: "restore".to_string(),
            pid: p.pid,
            proc_name: p.name.clone(),
            target_value: "0".to_string(),
            prev_nice: p.nice,
            optional: false,
        });
    }

    // 5. Candidatos opcionales bajo demanda (máximo 4)
    let mut opt_count = 0usize;
    if power_profile == "performance" && cpu_usage_pct < 10.0 && psi.cpu.some_avg10 < 0.5 {
        opt_count += 1;
        suggestions.push(SmartSuggestion {
            id: "opt:profile-balanced".to_string(),
            severity: "info".to_string(),
            category: "power".to_string(),
            title: "Perfil Rendimiento activo con carga baja".to_string(),
            detail: format!(
                "Carga CPU actual {:.1}% y contención PSI {:.2}%.",
                cpu_usage_pct, psi.cpu.some_avg10
            ),
            impact: "Pasar a Equilibrado ahorra batería y mantiene respuesta inmediata".to_string(),
            action: "power-profile".to_string(),
            pid: 0,
            proc_name: "amd_pstate".to_string(),
            target_value: "balanced".to_string(),
            prev_nice: 0,
            optional: true,
        });
    }

    if opt_count < 4 {
        let mut opt_procs: Vec<(&ProcessEntry, f64)> = all_procs
            .iter()
            .filter(|p| {
                is_eco_eligible(p)
                    && !used_pids.contains(&p.pid)
                    && p.nice <= 0
                    && (p.cpu_pct >= 2.5 || p.rss_mib >= 350.0)
            })
            .map(|p| (p, p.cpu_pct * 8.0 + p.rss_mib * 0.05))
            .collect();
        opt_procs.sort_by(|a, b| b.1.total_cmp(&a.1).then_with(|| a.0.pid.cmp(&b.0.pid)));

        for (p, _) in opt_procs.into_iter().take(4 - opt_count) {
            suggestions.push(SmartSuggestion {
                id: format!("opt-eco:{}", p.pid),
                severity: "info".to_string(),
                category: if p.rss_mib >= 350.0 && p.cpu_pct < 2.5 {
                    "memory"
                } else {
                    "cpu"
                }
                .to_string(),
                title: format!("Priorizar como secundario ({})", p.name),
                detail: format!(
                    "PID {} usa {:.1}% CPU y {:.1} MiB RSS (nice {}).",
                    p.pid, p.cpu_pct, p.rss_mib, p.nice
                ),
                impact: "Rebajar a nice +10 e ionice idle sin cerrar la tarea".to_string(),
                action: "eco".to_string(),
                pid: p.pid,
                proc_name: p.name.clone(),
                target_value: "10".to_string(),
                prev_nice: p.nice,
                optional: true,
            });
        }
    }

    HealthAssessment {
        health_score,
        pressure_state: pressure_state.to_string(),
        bottleneck: bottleneck.to_string(),
        suggestions,
    }
}

fn push_psi_json(out: &mut String, psi: &PsiSnapshot) {
    let _ = write!(
        out,
        "{{\"supported\":{},\"cpu\":{{\"some_avg10\":{:.2},\"some_avg60\":{:.2},\"full_avg10\":{:.2},\"full_avg60\":{:.2}}},\"memory\":{{\"some_avg10\":{:.2},\"some_avg60\":{:.2},\"full_avg10\":{:.2},\"full_avg60\":{:.2}}},\"io\":{{\"some_avg10\":{:.2},\"some_avg60\":{:.2},\"full_avg10\":{:.2},\"full_avg60\":{:.2}}}}}",
        psi.supported,
        safe_num(psi.cpu.some_avg10),
        safe_num(psi.cpu.some_avg60),
        safe_num(psi.cpu.full_avg10),
        safe_num(psi.cpu.full_avg60),
        safe_num(psi.memory.some_avg10),
        safe_num(psi.memory.some_avg60),
        safe_num(psi.memory.full_avg10),
        safe_num(psi.memory.full_avg60),
        safe_num(psi.io.some_avg10),
        safe_num(psi.io.some_avg60),
        safe_num(psi.io.full_avg10),
        safe_num(psi.io.full_avg60),
    );
}

fn push_suggestions_json(out: &mut String, suggestions: &[SmartSuggestion]) {
    out.push('[');
    for (i, s) in suggestions.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        let _ = write!(
            out,
            "{{\"id\":\"{}\",\"severity\":\"{}\",\"category\":\"{}\",\"title\":\"{}\",\"detail\":\"{}\",\"impact\":\"{}\",\"action\":\"{}\",\"pid\":{},\"proc_name\":\"{}\",\"target_value\":\"{}\",\"prev_nice\":{},\"optional\":{}}}",
            json_escape(&s.id),
            json_escape(&s.severity),
            json_escape(&s.category),
            json_escape(&s.title),
            json_escape(&s.detail),
            json_escape(&s.impact),
            json_escape(&s.action),
            s.pid,
            json_escape(&s.proc_name),
            json_escape(&s.target_value),
            s.prev_nice,
            s.optional
        );
    }
    out.push(']');
}

#[derive(Debug, Clone)]
pub struct MonitorFrame {
    pub cpu_model: String,
    pub cpu_threads: u32,
    pub cpu_usage_pct: f64,
    pub cpu_freq_mhz: f64,
    pub load_avg: [f64; 3],
    pub uptime_secs: u64,
    pub per_core_pct: Vec<f64>,
    pub cpu_temp_c: Option<f64>,
    pub package_power_watts: Option<f64>,
    pub fans: Vec<(String, u64)>,

    pub mem_total_mib: u64,
    pub mem_used_mib: u64,
    pub mem_avail_mib: u64,
    pub mem_cached_mib: u64,
    pub mem_pct: f64,
    pub swap_total_mib: u64,
    pub swap_used_mib: u64,
    pub swap_pct: f64,

    pub igpu_model: String,
    pub gpu_usage_pct: u32,
    pub gpu_temp_c: Option<f64>,
    pub dgpu_present: bool,
    pub dgpu_name: String,
    pub dgpu_power_state: String,
    pub dgpu_usage_pct: u32,
    pub dgpu_temp_c: Option<f64>,
    pub dgpu_vram_used_mib: u64,
    pub dgpu_vram_total_mib: Option<u64>,
    pub dgpu_power_watts: Option<f64>,

    pub disk_read_kibs: f64,
    pub disk_write_kibs: f64,
    pub nvme_temp_c: Option<f64>,
    pub disks: Vec<DiskMount>,

    pub net_rx_kibs: f64,
    pub net_tx_kibs: f64,
    pub net_rx_total_mib: f64,
    pub net_tx_total_mib: f64,
    pub active_iface: String,

    pub total_processes: usize,
    pub running_processes: usize,
    pub processes: Vec<ProcessEntry>,

    pub power_profile: String,
    pub psi: PsiSnapshot,
    pub health_score: u8,
    pub pressure_state: String,
    pub bottleneck: String,
    pub suggestions: Vec<SmartSuggestion>,
}

impl MonitorFrame {
    pub fn to_optimize_json(&self) -> String {
        let mut out = String::with_capacity(1024);
        let _ = write!(
            out,
            "{{\"health_score\":{},\"pressure_state\":\"{}\",\"bottleneck\":\"{}\",\"power_profile\":\"{}\",\"psi\":",
            self.health_score,
            json_escape(&self.pressure_state),
            json_escape(&self.bottleneck),
            json_escape(&self.power_profile)
        );
        push_psi_json(&mut out, &self.psi);
        out.push_str(",\"suggestions\":");
        push_suggestions_json(&mut out, &self.suggestions);
        out.push('}');
        out
    }

    pub fn to_json(&self) -> String {
        let mut out = String::with_capacity(4096);
        out.push('{');
        let _ = write!(
            out,
            "\"cpu_model\":\"{}\",\"cpu_threads\":{},\"cpu_usage_pct\":{:.1},\"cpu_freq_mhz\":{:.1},\"load_avg\":[{:.2},{:.2},{:.2}],\"uptime_secs\":{}",
            json_escape(&self.cpu_model),
            self.cpu_threads,
            safe_num(self.cpu_usage_pct),
            safe_num(self.cpu_freq_mhz),
            safe_num(self.load_avg[0]),
            safe_num(self.load_avg[1]),
            safe_num(self.load_avg[2]),
            self.uptime_secs
        );

        out.push_str(",\"per_core_pct\":[");
        for (i, v) in self.per_core_pct.iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            let _ = write!(out, "{:.1}", safe_num(*v));
        }
        out.push(']');

        out.push_str(",\"cpu_temp_c\":");
        push_opt_f64(&mut out, self.cpu_temp_c, 1);
        out.push_str(",\"package_power_watts\":");
        push_opt_f64(&mut out, self.package_power_watts, 2);

        out.push_str(",\"fans\":[");
        for (i, (sensor, rpm)) in self.fans.iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            let _ = write!(
                out,
                "{{\"sensor\":\"{}\",\"rpm\":{rpm}}}",
                json_escape(sensor)
            );
        }
        out.push(']');

        let _ = write!(
            out,
            ",\"mem_total_mib\":{},\"mem_used_mib\":{},\"mem_avail_mib\":{},\"mem_cached_mib\":{},\"mem_pct\":{:.1},\"swap_total_mib\":{},\"swap_used_mib\":{},\"swap_pct\":{:.1}",
            self.mem_total_mib,
            self.mem_used_mib,
            self.mem_avail_mib,
            self.mem_cached_mib,
            safe_num(self.mem_pct),
            self.swap_total_mib,
            self.swap_used_mib,
            safe_num(self.swap_pct),
        );

        let _ = write!(
            out,
            ",\"igpu_model\":\"{}\",\"gpu_usage_pct\":{},\"gpu_temp_c\":",
            json_escape(&self.igpu_model),
            self.gpu_usage_pct
        );
        push_opt_f64(&mut out, self.gpu_temp_c, 1);

        let _ = write!(
            out,
            ",\"dgpu_present\":{},\"dgpu_name\":\"{}\",\"dgpu_power_state\":\"{}\",\"dgpu_usage_pct\":{},\"dgpu_temp_c\":",
            self.dgpu_present,
            json_escape(&self.dgpu_name),
            json_escape(&self.dgpu_power_state),
            self.dgpu_usage_pct
        );
        push_opt_f64(&mut out, self.dgpu_temp_c, 1);
        let _ = write!(out, ",\"dgpu_vram_used_mib\":{}", self.dgpu_vram_used_mib);
        out.push_str(",\"dgpu_vram_total_mib\":");
        match self.dgpu_vram_total_mib {
            Some(v) => {
                let _ = write!(out, "{v}");
            }
            None => out.push_str("null"),
        }
        out.push_str(",\"dgpu_power_watts\":");
        push_opt_f64(&mut out, self.dgpu_power_watts, 2);

        let _ = write!(
            out,
            ",\"disk_read_kibs\":{:.1},\"disk_write_kibs\":{:.1},\"nvme_temp_c\":",
            safe_num(self.disk_read_kibs),
            safe_num(self.disk_write_kibs)
        );
        push_opt_f64(&mut out, self.nvme_temp_c, 1);

        out.push_str(",\"disks\":[");
        for (i, d) in self.disks.iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            let _ = write!(
                out,
                "{{\"mount\":\"{}\",\"fs\":\"{}\",\"total_gib\":{:.2},\"used_gib\":{:.2},\"pct\":{:.1}}}",
                json_escape(&d.mount),
                json_escape(&d.fs),
                safe_num(d.total_gib),
                safe_num(d.used_gib),
                safe_num(d.pct)
            );
        }
        out.push(']');

        let _ = write!(
            out,
            ",\"net_rx_kibs\":{:.1},\"net_tx_kibs\":{:.1},\"net_rx_total_mib\":{:.1},\"net_tx_total_mib\":{:.1},\"active_iface\":\"{}\"",
            safe_num(self.net_rx_kibs),
            safe_num(self.net_tx_kibs),
            safe_num(self.net_rx_total_mib),
            safe_num(self.net_tx_total_mib),
            json_escape(&self.active_iface)
        );

        let _ = write!(
            out,
            ",\"total_processes\":{},\"running_processes\":{},\"processes\":[",
            self.total_processes, self.running_processes
        );
        for (i, p) in self.processes.iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            let _ = write!(
                out,
                "{{\"pid\":{},\"name\":\"{}\",\"cmdline\":\"{}\",\"state\":\"{}\",\"nice\":{},\"threads\":{},\"cpu_pct\":{:.1},\"rss_mib\":{:.1},\"vm_rss_mib\":{:.1},\"mine\":{},\"protected\":{}}}",
                p.pid,
                json_escape(&p.name),
                json_escape(&p.cmdline),
                json_escape(&p.state),
                p.nice,
                p.threads,
                safe_num(p.cpu_pct),
                safe_num(p.rss_mib),
                safe_num(p.vm_rss_mib),
                p.mine,
                p.protected
            );
        }
        out.push(']');

        let _ = write!(
            out,
            ",\"power_profile\":\"{}\",\"health_score\":{},\"pressure_state\":\"{}\",\"bottleneck\":\"{}\",\"psi\":",
            json_escape(&self.power_profile),
            self.health_score,
            json_escape(&self.pressure_state),
            json_escape(&self.bottleneck)
        );
        push_psi_json(&mut out, &self.psi);
        out.push_str(",\"suggestions\":");
        push_suggestions_json(&mut out, &self.suggestions);
        out.push('}');
        out
    }
}

struct DeltaBaseline {
    at: Instant,
    stat: ProcStatSample,
    disk_sectors: (u64, u64),
    net: NetSample,
    proc_ticks: HashMap<(u32, u64), u64>,
    rapl_uj: Option<u64>,
}

struct MonitorCollector {
    cpu_model: String,
    cpu_threads: u32,
    self_uid: Option<u32>,
    self_pid: u32,
    gpu_topo: StaticGpuTopology,
    df_cache: Vec<DiskMount>,
    df_cached_at: Option<Instant>,
    baseline: DeltaBaseline,
}

impl MonitorCollector {
    fn new() -> Self {
        let sys = detect_system();
        let gpu_topo = build_static_gpu_topology();
        let self_uid = read_self_real_uid(Path::new("/proc"));
        let self_pid = std::process::id();

        let stat = fs::read_to_string("/proc/stat")
            .ok()
            .and_then(|s| parse_proc_stat(&s))
            .unwrap_or_default();
        let disk_sectors = fs::read_to_string("/proc/diskstats")
            .map(|s| parse_proc_diskstats(&s))
            .unwrap_or((0, 0));
        let net = fs::read_to_string("/proc/net/dev")
            .map(|s| parse_proc_net_dev(&s))
            .unwrap_or_default();
        let proc_ticks = scan_proc_cpu_ticks();
        let rapl_uj = read_rapl_energy_uj();

        Self {
            cpu_model: sys.cpu_model,
            cpu_threads: sys.cpu_threads,
            self_uid,
            self_pid,
            gpu_topo,
            df_cache: Vec::new(),
            df_cached_at: None,
            baseline: DeltaBaseline {
                at: Instant::now(),
                stat,
                disk_sectors,
                net,
                proc_ticks,
                rapl_uj,
            },
        }
    }

    fn cached_disks(&mut self, now: Instant) -> Vec<DiskMount> {
        let expired = self
            .df_cached_at
            .is_none_or(|t| now.saturating_duration_since(t) >= Duration::from_secs(DF_CACHE_TTL_SECS));
        if expired {
            self.df_cache = read_disks_df();
            self.df_cached_at = Some(now);
        }
        self.df_cache.clone()
    }

    fn sample_frame(&mut self, limit: usize, sort: MonitorSort) -> MonitorFrame {
        let now = Instant::now();
        let dt_secs = now
            .saturating_duration_since(self.baseline.at)
            .as_secs_f64()
            .max(0.001);

        let stat_now = fs::read_to_string("/proc/stat")
            .ok()
            .and_then(|s| parse_proc_stat(&s))
            .unwrap_or_default();
        let disk_now = fs::read_to_string("/proc/diskstats")
            .map(|s| parse_proc_diskstats(&s))
            .unwrap_or((0, 0));
        let net_now = fs::read_to_string("/proc/net/dev")
            .map(|s| parse_proc_net_dev(&s))
            .unwrap_or_default();

        let dt_stat_total = stat_now.total_all.saturating_sub(self.baseline.stat.total_all);
        let cpu_usage_pct = compute_cpu_usage_pct(
            (self.baseline.stat.total_all, self.baseline.stat.idle_all),
            (stat_now.total_all, stat_now.idle_all),
        );
        let per_core_pct = compute_per_core_pct(&self.baseline.stat, &stat_now);

        let (total_processes, running_processes, mut processes, next_proc_ticks) =
            scan_processes(
                &self.baseline.proc_ticks,
                dt_stat_total,
                self.self_uid,
                self.self_pid,
            );

        let disk_read_kibs = round1(
            ((disk_now.0.saturating_sub(self.baseline.disk_sectors.0) as f64) * 0.5) / dt_secs,
        );
        let disk_write_kibs = round1(
            ((disk_now.1.saturating_sub(self.baseline.disk_sectors.1) as f64) * 0.5) / dt_secs,
        );

        let (net_rx_kibs, net_tx_kibs, net_rx_total_mib, net_tx_total_mib, active_iface) =
            compute_net_metrics(&self.baseline.net, &net_now, dt_secs);

        let hwmon = read_hwmon_readings();
        let rapl_now = if hwmon.package_power_watts.is_none() {
            read_rapl_energy_uj()
        } else {
            None
        };
        let package_power_watts = hwmon
            .package_power_watts
            .or_else(|| compute_rapl_watts(self.baseline.rapl_uj, rapl_now, dt_secs));

        let mem = fs::read_to_string("/proc/meminfo")
            .map(|s| parse_proc_meminfo(&s))
            .unwrap_or_default();
        let cpu_freq_mhz = read_cpu_freq_mhz(self.cpu_threads);
        let load_avg = read_load_avg();
        let uptime_secs = read_uptime_secs();
        let disks = self.cached_disks(now);

        let gpu_usage_pct = read_igpu_usage_pct(self.gpu_topo.primary_dev_dir.as_deref());
        let dgpu = read_dgpu_sample(&self.gpu_topo);

        let psi = read_psi_snapshot_from(Path::new("/proc"));
        let power_profile = read_live_power_profile();
        let assessment = evaluate_health_and_suggestions(
            &psi,
            cpu_usage_pct,
            hwmon.cpu_temp_c,
            mem.mem_pct,
            mem.swap_pct,
            &power_profile,
            &processes,
        );
        sort_and_truncate_processes(&mut processes, sort, limit);

        self.baseline = DeltaBaseline {
            at: now,
            stat: stat_now,
            disk_sectors: disk_now,
            net: net_now,
            proc_ticks: next_proc_ticks,
            rapl_uj: rapl_now,
        };

        MonitorFrame {
            cpu_model: self.cpu_model.clone(),
            cpu_threads: self.cpu_threads,
            cpu_usage_pct,
            cpu_freq_mhz,
            load_avg,
            uptime_secs,
            per_core_pct,
            cpu_temp_c: hwmon.cpu_temp_c,
            package_power_watts,
            fans: hwmon.fans,
            mem_total_mib: mem.mem_total_mib,
            mem_used_mib: mem.mem_used_mib,
            mem_avail_mib: mem.mem_avail_mib,
            mem_cached_mib: mem.mem_cached_mib,
            mem_pct: mem.mem_pct,
            swap_total_mib: mem.swap_total_mib,
            swap_used_mib: mem.swap_used_mib,
            swap_pct: mem.swap_pct,
            igpu_model: self.gpu_topo.igpu_model.clone(),
            gpu_usage_pct,
            gpu_temp_c: hwmon.gpu_temp_c,
            dgpu_present: dgpu.present,
            dgpu_name: dgpu.name,
            dgpu_power_state: dgpu.power_state,
            dgpu_usage_pct: dgpu.usage_pct,
            dgpu_temp_c: dgpu.temp_c,
            dgpu_vram_used_mib: dgpu.vram_used_mib,
            dgpu_vram_total_mib: dgpu.vram_total_mib,
            dgpu_power_watts: dgpu.power_watts,
            disk_read_kibs,
            disk_write_kibs,
            nvme_temp_c: hwmon.nvme_temp_c,
            disks,
            net_rx_kibs,
            net_tx_kibs,
            net_rx_total_mib,
            net_tx_total_mib,
            active_iface,
            total_processes,
            running_processes,
            processes,
            power_profile,
            psi,
            health_score: assessment.health_score,
            pressure_state: assessment.pressure_state,
            bottleneck: assessment.bottleneck,
            suggestions: assessment.suggestions,
        }
    }
}

fn validate_proc_ownership(
    proc_root: &Path,
    self_pid: u32,
    self_uid: u32,
    target_pid: u32,
    block_session_critical: bool,
    op_label: &str,
) -> Result<String, String> {
    if target_pid <= 1 {
        return Err(format!(
            "Operación bloqueada: no se permite {op_label} al PID {target_pid} (proceso crítico del sistema)"
        ));
    }
    if target_pid == self_pid {
        return Err(format!(
            "Operación bloqueada: nimbo no puede ejecutar '{op_label}' sobre sí mismo"
        ));
    }

    let pid_dir = proc_root.join(target_pid.to_string());
    let comm_raw = fs::read_to_string(pid_dir.join("comm"))
        .map_err(|_| format!("El proceso PID {target_pid} no existe o no es accesible"))?;
    let comm = comm_raw.trim().to_string();
    let blocked = if block_session_critical {
        is_session_critical_process_name(&comm)
    } else {
        is_protected_process_name(&comm)
    };
    if blocked {
        return Err(format!(
            "Proceso protegido de sesión ({comm}, PID {target_pid}): operación '{op_label}' denegada"
        ));
    }

    let status_raw = fs::read_to_string(pid_dir.join("status"))
        .map_err(|_| format!("No se pudo leer /proc/{target_pid}/status"))?;
    let target_uid = parse_proc_status_metrics(&status_raw)
        .real_uid
        .ok_or_else(|| format!("No se pudo verificar el UID real de PID {target_pid}"))?;

    if target_uid != self_uid {
        return Err(format!(
            "Permiso denegado: PID {target_pid} pertenece al UID {target_uid} (actual: {self_uid})"
        ));
    }

    Ok(comm)
}

pub fn validate_signal_target_in(
    proc_root: &Path,
    self_pid: u32,
    self_uid: u32,
    target_pid: u32,
    sig: &str,
) -> Result<String, String> {
    let norm_sig = parse_signal_name(sig)?;
    let _comm = validate_proc_ownership(
        proc_root,
        self_pid,
        self_uid,
        target_pid,
        false,
        &format!("señal '{norm_sig}'"),
    )?;
    Ok(norm_sig)
}

pub fn execute_signal(pid: u32, sig: &str) -> Result<String, String> {
    let proc_root = Path::new("/proc");
    let self_uid = read_self_real_uid(proc_root)
        .ok_or_else(|| "No se pudo determinar el UID real del proceso actual".to_string())?;
    let norm_sig = validate_signal_target_in(proc_root, std::process::id(), self_uid, pid, sig)?;

    let out = Command::new("kill")
        .args(["-s", &norm_sig, &pid.to_string()])
        .output()
        .map_err(|e| format!("No se pudo ejecutar 'kill': {e}"))?;

    if !out.status.success() {
        let err_txt = String::from_utf8_lossy(&out.stderr).trim().to_string();
        let msg = if err_txt.is_empty() {
            format!("'kill -s {norm_sig} {pid}' falló con código {:?}", out.status.code())
        } else {
            err_txt
        };
        return Err(msg);
    }

    Ok(norm_sig)
}

fn read_pid_stat_info(proc_root: &Path, pid: u32) -> Option<ProcStatPid> {
    let raw = fs::read_to_string(proc_root.join(pid.to_string()).join("stat")).ok()?;
    parse_proc_pid_stat(pid, &raw)
}

fn run_renice(pid: u32, nice: i32) -> Result<(), String> {
    let out = Command::new("renice")
        .args(["-n", &nice.to_string(), "-p", &pid.to_string()])
        .output()
        .map_err(|e| format!("No se pudo ejecutar 'renice': {e}"))?;
    if !out.status.success() {
        let err_txt = String::from_utf8_lossy(&out.stderr).trim().to_string();
        let msg = if err_txt.is_empty() {
            format!("'renice -n {nice} -p {pid}' falló con código {:?}", out.status.code())
        } else {
            err_txt
        };
        return Err(msg);
    }
    Ok(())
}

pub fn execute_optimize(action: &OptimizeAction) -> Result<String, String> {
    let proc_root = Path::new("/proc");
    match action {
        OptimizeAction::Analyze => {
            let mut collector = MonitorCollector::new();
            thread::sleep(Duration::from_millis(SNAPSHOT_DELTA_MS));
            let frame = collector.sample_frame(DEFAULT_LIMIT, MonitorSort::Cpu);
            Ok(frame.to_optimize_json())
        }
        OptimizeAction::Eco { pid, nice } => {
            let self_uid = read_self_real_uid(proc_root)
                .ok_or_else(|| "No se pudo determinar el UID real del proceso actual".to_string())?;
            let comm = validate_proc_ownership(
                proc_root,
                std::process::id(),
                self_uid,
                *pid,
                true,
                "modo eco",
            )?;
            let prev_nice = read_pid_stat_info(proc_root, *pid).map(|s| s.nice).unwrap_or(0);
            run_renice(*pid, *nice)?;
            let ionice_idle = Command::new("ionice")
                .args(["-c", "3", "-p", &pid.to_string()])
                .output()
                .map(|o| o.status.success())
                .unwrap_or(false);
            Ok(format!(
                "{{\"ok\":true,\"action\":\"eco\",\"pid\":{},\"proc_name\":\"{}\",\"prev_nice\":{},\"new_nice\":{},\"ionice_idle\":{}}}",
                pid,
                json_escape(&comm),
                prev_nice,
                nice,
                ionice_idle
            ))
        }
        OptimizeAction::Restore { pid, nice } => {
            let self_uid = read_self_real_uid(proc_root)
                .ok_or_else(|| "No se pudo determinar el UID real del proceso actual".to_string())?;
            let comm = validate_proc_ownership(
                proc_root,
                std::process::id(),
                self_uid,
                *pid,
                false,
                "restaurar prioridad",
            )?;
            let was_stopped = read_pid_stat_info(proc_root, *pid)
                .map(|s| s.state == "T")
                .unwrap_or(false);
            run_renice(*pid, *nice)?;
            let _ = Command::new("ionice")
                .args(["-c", "2", "-n", "4", "-p", &pid.to_string()])
                .output();
            let mut resumed = false;
            if was_stopped {
                let out = Command::new("kill")
                    .args(["-s", "CONT", &pid.to_string()])
                    .output()
                    .map_err(|e| format!("No se pudo reanudar PID {pid}: {e}"))?;
                if !out.status.success() {
                    let err_txt = String::from_utf8_lossy(&out.stderr).trim().to_string();
                    return Err(if err_txt.is_empty() {
                        format!("'kill -s CONT {pid}' falló")
                    } else {
                        err_txt
                    });
                }
                resumed = true;
            }
            Ok(format!(
                "{{\"ok\":true,\"action\":\"restore\",\"pid\":{},\"proc_name\":\"{}\",\"new_nice\":{},\"resumed\":{}}}",
                pid,
                json_escape(&comm),
                nice,
                resumed
            ))
        }
        OptimizeAction::PowerProfile { profile } => {
            let norm_prof = parse_power_profile_val(profile)?;
            let prev_profile = read_live_power_profile();
            let out = Command::new("powerprofilesctl")
                .args(["set", &norm_prof])
                .output()
                .map_err(|e| format!("No se pudo ejecutar 'powerprofilesctl': {e}"))?;
            if !out.status.success() {
                let err_txt = String::from_utf8_lossy(&out.stderr).trim().to_string();
                let msg = if err_txt.is_empty() {
                    format!(
                        "'powerprofilesctl set {norm_prof}' falló con código {:?}",
                        out.status.code()
                    )
                } else {
                    err_txt
                };
                return Err(msg);
            }
            Ok(format!(
                "{{\"ok\":true,\"action\":\"power-profile\",\"prev_profile\":\"{}\",\"profile\":\"{}\"}}",
                json_escape(&prev_profile),
                json_escape(&norm_prof)
            ))
        }
    }
}

fn print_human_optimize(f: &MonitorFrame) {
    println!(
        "Salud  : {}/100 ({}) · cuello: {} · perfil: {}",
        f.health_score, f.pressure_state, f.bottleneck, f.power_profile
    );
    println!(
        "PSI 10s: CPU some {:.2}% | RAM some {:.2}% (full {:.2}%) | E/S some {:.2}% (full {:.2}%)",
        f.psi.cpu.some_avg10,
        f.psi.memory.some_avg10,
        f.psi.memory.full_avg10,
        f.psi.io.some_avg10,
        f.psi.io.full_avg10
    );
    if f.suggestions.is_empty() {
        println!("Sugerencias: Sin cuellos de botella ni candidatos pesados en segundo plano.");
        return;
    }
    println!("\nSugerencias ({}):", f.suggestions.len());
    for s in &f.suggestions {
        let tag = if s.optional { "OPCIONAL" } else { s.severity.as_str() };
        println!("  [{tag}] {} — {} ({})", s.title, s.detail, s.impact);
    }
}

pub fn run_monitor(cmd: &MonitorCommand, json: bool) {
    match cmd {
        MonitorCommand::Help => print_monitor_help(),
        MonitorCommand::Snapshot { limit, sort } => {
            let mut collector = MonitorCollector::new();
            thread::sleep(Duration::from_millis(SNAPSHOT_DELTA_MS));
            let frame = collector.sample_frame(*limit, *sort);
            if json {
                let mut out = io::stdout().lock();
                let _ = writeln!(out, "{}", frame.to_json());
                let _ = out.flush();
            } else {
                print_human_snapshot(&frame);
            }
        }
        MonitorCommand::Stream {
            interval_ms,
            limit,
            sort,
        } => {
            let mut collector = MonitorCollector::new();
            thread::sleep(Duration::from_millis(SNAPSHOT_DELTA_MS));

            let budget = Duration::from_millis(*interval_ms);
            let mut out = BufWriter::new(io::stdout().lock());
            loop {
                let tick_start = Instant::now();
                let frame = collector.sample_frame(*limit, *sort);
                let line = frame.to_json();
                if writeln!(out, "{line}").is_err() || out.flush().is_err() {
                    break;
                }
                let elapsed = tick_start.elapsed();
                if elapsed < budget {
                    thread::sleep(budget - elapsed);
                }
            }
        }
        MonitorCommand::Signal { pid, sig } => match execute_signal(*pid, sig) {
            Ok(norm_sig) => {
                println!(
                    "{{\"ok\":true,\"pid\":{},\"signal\":\"{}\"}}",
                    pid,
                    json_escape(&norm_sig)
                );
            }
            Err(err) => {
                println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
            }
        },
        MonitorCommand::Optimize(OptimizeAction::Analyze) => {
            let mut collector = MonitorCollector::new();
            thread::sleep(Duration::from_millis(SNAPSHOT_DELTA_MS));
            let frame = collector.sample_frame(DEFAULT_LIMIT, MonitorSort::Cpu);
            if json {
                println!("{}", frame.to_optimize_json());
            } else {
                print_human_optimize(&frame);
            }
        }
        MonitorCommand::Optimize(action) => match execute_optimize(action) {
            Ok(ok_json) => println!("{ok_json}"),
            Err(err) => {
                println!("{{\"ok\":false,\"error\":\"{}\"}}", json_escape(&err));
            }
        },
    }
}

fn print_human_snapshot(f: &MonitorFrame) {
    println!("=== NIMBO MONITOR ===");
    println!(
        "Salud  : {}/100 ({}) | perfil {} | PSI 10s CPU {:.2}% RAM {:.2}% E/S {:.2}%",
        f.health_score,
        f.pressure_state,
        f.power_profile,
        f.psi.cpu.some_avg10,
        f.psi.memory.some_avg10,
        f.psi.io.some_avg10
    );
    println!(
        "CPU    : {} ({} hilos) | {:.1}% | {:.0} MHz | load {:.2} {:.2} {:.2} | uptime {}s",
        f.cpu_model,
        f.cpu_threads,
        f.cpu_usage_pct,
        f.cpu_freq_mhz,
        f.load_avg[0],
        f.load_avg[1],
        f.load_avg[2],
        f.uptime_secs
    );
    println!(
        "Temp/W : CPU {} °C | GPU {} °C | NVMe {} °C | Paquete {} W",
        f.cpu_temp_c
            .map(|v| format!("{v:.1}"))
            .unwrap_or_else(|| "—".to_string()),
        f.gpu_temp_c
            .map(|v| format!("{v:.1}"))
            .unwrap_or_else(|| "—".to_string()),
        f.nvme_temp_c
            .map(|v| format!("{v:.1}"))
            .unwrap_or_else(|| "—".to_string()),
        f.package_power_watts
            .map(|v| format!("{v:.2}"))
            .unwrap_or_else(|| "—".to_string()),
    );
    println!(
        "RAM    : {} / {} MiB ({:.1}%) | caché {} MiB | libre {} MiB | Swap {} / {} MiB ({:.1}%)",
        f.mem_used_mib,
        f.mem_total_mib,
        f.mem_pct,
        f.mem_cached_mib,
        f.mem_avail_mib,
        f.swap_used_mib,
        f.swap_total_mib,
        f.swap_pct
    );
    println!(
        "GPUs   : iGPU={} ({}%) | dGPU={} [{}]",
        f.igpu_model, f.gpu_usage_pct, f.dgpu_name, f.dgpu_power_state
    );
    println!(
        "E/S    : Disco R {:.1} / W {:.1} KiB/s | Red ({}) RX {:.1} / TX {:.1} KiB/s",
        f.disk_read_kibs,
        f.disk_write_kibs,
        if f.active_iface.is_empty() {
            "—"
        } else {
            &f.active_iface
        },
        f.net_rx_kibs,
        f.net_tx_kibs
    );
    println!(
        "\nProcesos ({} totales, {} ejecutando, mostrando {}):",
        f.total_processes,
        f.running_processes,
        f.processes.len()
    );
    for p in &f.processes {
        let prot = if p.protected { " [PROT]" } else { "" };
        println!(
            "  {:>7} {:<16} {:>5.1}% {:>7.1} MiB {:>3}T [{}]{}",
            p.pid, p.name, p.cpu_pct, p.rss_mib, p.threads, p.state, prot
        );
    }
}

fn safe_num(v: f64) -> f64 {
    if v.is_finite() { v } else { 0.0 }
}

fn round1(v: f64) -> f64 {
    if v.is_finite() {
        (v * 10.0).round() / 10.0
    } else {
        0.0
    }
}

fn round2(v: f64) -> f64 {
    if v.is_finite() {
        (v * 100.0).round() / 100.0
    } else {
        0.0
    }
}

fn pct1(part: f64, total: f64) -> f64 {
    if total <= 0.0 || !part.is_finite() || !total.is_finite() {
        0.0
    } else {
        round1(((part * 100.0) / total).clamp(0.0, 100.0))
    }
}

fn push_opt_f64(out: &mut String, opt: Option<f64>, decimals: usize) {
    match opt {
        Some(v) if v.is_finite() => {
            let _ = write!(out, "{v:.decimals$}");
        }
        _ => out.push_str("null"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    #[test]
    fn test_proc_stat_deltas_and_per_core() {
        let s0_raw = "\
cpu  1000 0 200 8800 0 0 0 0 0 0
cpu0 500 0 100 4400 0 0 0 0 0 0
cpu1 500 0 100 4400 0 0 0 0 0 0
";
        let s1_raw = "\
cpu  1200 0 250 9350 0 0 0 0 0 0
cpu0 680 0 120 4600 0 0 0 0 0 0
cpu1 520 0 130 4750 0 0 0 0 0 0
";
        let s0 = parse_proc_stat(s0_raw).expect("s0 parsed");
        let s1 = parse_proc_stat(s1_raw).expect("s1 parsed");

        // Total delta = 10800 - 10000 = 800, idle delta = 9350 - 8800 = 550 -> busy = 250 -> 31.25 -> 31.3%
        let total_pct = compute_cpu_usage_pct((s0.total_all, s0.idle_all), (s1.total_all, s1.idle_all));
        assert!((total_pct - 31.3).abs() < 0.05);

        let per_core = compute_per_core_pct(&s0, &s1);
        assert_eq!(per_core.len(), 2);
        // cpu0: total 5400 - 5000 = 400, idle 4600 - 4400 = 200 -> 50.0%
        assert!((per_core[0] - 50.0).abs() < 0.05);
        // cpu1: total 5400 - 5000 = 400, idle 4750 - 4400 = 350 -> 12.5%
        assert!((per_core[1] - 12.5).abs() < 0.05);

        // Delta cero debe devolver 0.0 sin NaN
        assert_eq!(compute_cpu_usage_pct((100, 50), (100, 50)), 0.0);
    }

    #[test]
    fn test_diskstats_whole_disk_filter_and_sectors() {
        assert!(is_whole_disk_name("nvme0n1"));
        assert!(is_whole_disk_name("nvme10n2"));
        assert!(!is_whole_disk_name("nvme0n1p1"));
        assert!(!is_whole_disk_name("nvme0n1p2"));

        assert!(is_whole_disk_name("sda"));
        assert!(is_whole_disk_name("sdb"));
        assert!(!is_whole_disk_name("sda1"));

        assert!(is_whole_disk_name("vda"));
        assert!(!is_whole_disk_name("vda2"));

        assert!(is_whole_disk_name("mmcblk0"));
        assert!(!is_whole_disk_name("mmcblk0p1"));
        assert!(!is_whole_disk_name("mmcblk0boot0"));

        assert!(!is_whole_disk_name("zram0"));
        assert!(!is_whole_disk_name("loop0"));
        assert!(!is_whole_disk_name("dm-0"));

        let sample = "\
 259       0 nvme0n1 100 0 1000 10 200 0 2000 20 0 0 0 0 0 0 0 0 0
 259       1 nvme0n1p1 50 0 400 5 10 0 100 2 0 0 0 0 0 0 0 0 0
 259       2 nvme0n1p2 50 0 600 5 190 0 1900 18 0 0 0 0 0 0 0 0 0
   8       0 sda 10 0 500 1 20 0 300 2 0 0 0 0 0 0 0 0 0
   8       1 sda1 10 0 500 1 20 0 300 2 0 0 0 0 0 0 0 0 0
 253       0 zram0 10 0 999 1 10 0 999 1 0 0 0 0 0 0 0 0 0
";
        let (r_sec, w_sec) = parse_proc_diskstats(sample);
        assert_eq!(r_sec, 1500);
        assert_eq!(w_sec, 2300);
    }

    #[test]
    fn test_signal_blocks_pid_zero_one_self_protected_and_wrong_uid() {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let root = std::env::temp_dir().join(format!(
            "nimbo-monitor-signal-test-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&root).unwrap();

        let mk_proc = |pid: u32, comm: &str, uid: u32| {
            let p = root.join(pid.to_string());
            fs::create_dir_all(&p).unwrap();
            fs::write(p.join("comm"), format!("{comm}\n")).unwrap();
            fs::write(
                p.join("status"),
                format!("Name:\t{comm}\nUid:\t{uid}\t{uid}\t{uid}\t{uid}\n"),
            )
            .unwrap();
        };

        mk_proc(1, "systemd", 0);
        mk_proc(100, "Hyprland", 1000);
        mk_proc(101, "quickshell", 1000);
        mk_proc(102, "qs", 1000);
        mk_proc(103, "systemd", 1000);
        mk_proc(200, "root-daemon", 0);
        mk_proc(300, "kitty", 1000);
        mk_proc(400, "nimbo", 1000);

        assert!(validate_signal_target_in(&root, 400, 1000, 0, "TERM").is_err());
        assert!(validate_signal_target_in(&root, 400, 1000, 1, "TERM").is_err());
        assert!(validate_signal_target_in(&root, 400, 1000, 400, "TERM").is_err());
        assert!(validate_signal_target_in(&root, 400, 1000, 100, "TERM").is_err());
        assert!(validate_signal_target_in(&root, 400, 1000, 101, "KILL").is_err());
        assert!(validate_signal_target_in(&root, 400, 1000, 102, "INT").is_err());
        assert!(validate_signal_target_in(&root, 400, 1000, 103, "STOP").is_err());
        assert!(validate_signal_target_in(&root, 400, 1000, 200, "TERM").is_err());
        assert!(validate_signal_target_in(&root, 400, 1000, 999, "TERM").is_err());

        assert_eq!(
            validate_signal_target_in(&root, 400, 1000, 300, "term").as_deref(),
            Ok("TERM")
        );

        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn test_parse_monitor_cli_args() {
        let def = parse_monitor_args(&[]).expect("default snapshot");
        assert_eq!(
            def,
            MonitorCommand::Snapshot {
                limit: DEFAULT_LIMIT,
                sort: MonitorSort::Cpu
            }
        );

        let snap = parse_monitor_args(&[
            "snapshot".into(),
            "--limit".into(),
            "5".into(),
            "--sort".into(),
            "rss".into(),
            "--json".into(),
        ])
        .expect("snapshot with limit 5");
        assert_eq!(
            snap,
            MonitorCommand::Snapshot {
                limit: 5,
                sort: MonitorSort::Rss
            }
        );

        let stream = parse_monitor_args(&[
            "stream".into(),
            "--interval-ms".into(),
            "1000".into(),
            "--limit=120".into(),
            "--sort=name".into(),
        ])
        .expect("stream valid");
        assert_eq!(
            stream,
            MonitorCommand::Stream {
                interval_ms: 1000,
                limit: 120,
                sort: MonitorSort::Name
            }
        );

        let sig = parse_monitor_args(&[
            "signal".into(),
            "--pid".into(),
            "12345".into(),
            "--sig".into(),
            "kill".into(),
        ])
        .expect("signal valid");
        assert_eq!(
            sig,
            MonitorCommand::Signal {
                pid: 12345,
                sig: "KILL".into()
            }
        );

        assert!(parse_monitor_args(&["snapshot".into(), "--limit".into(), "0".into()]).is_err());
        assert!(parse_monitor_args(&["snapshot".into(), "--limit".into(), "301".into()]).is_err());
        assert!(parse_monitor_args(&["stream".into(), "--interval-ms".into(), "250".into()]).is_err());
        assert!(parse_monitor_args(&["stream".into(), "--interval-ms".into(), "9000".into()]).is_err());
        assert!(parse_monitor_args(&["snapshot".into(), "--sort".into(), "bogus".into()]).is_err());
        assert!(parse_monitor_args(&["signal".into(), "--pid".into(), "10".into()]).is_err());
        assert!(
            parse_monitor_args(&[
                "signal".into(),
                "--pid".into(),
                "10".into(),
                "--sig".into(),
                "HUP".into()
            ])
            .is_err()
        );
    }

    #[test]
    fn test_parse_proc_pid_stat_with_parens_and_spaces_and_json_roundtrip() {
        let raw = "4242 (Web Content (1)) S 100 100 100 0 -1 4194304 10 0 0 0 120 35 0 0 20 0 8 0 987654 1024000 512 18446744073709551615 0 0 0 0 0 0 0 0 0 0 0 0 17 3 0 0 0 0 0 0 0 0 0 0 0 0 0";
        let st = parse_proc_pid_stat(4242, raw).expect("stat with parens");
        assert_eq!(st.pid, 4242);
        assert_eq!(st.name, "Web Content (1)");
        assert_eq!(st.state, "S");
        assert_eq!(st.utime, 120);
        assert_eq!(st.stime, 35);
        assert_eq!(st.nice, 0);
        assert_eq!(st.threads, 8);
        assert_eq!(st.starttime, 987654);

        let df_sample = "\
Filesystem     1024-blocks       Used  Available Capacity Mounted on
/dev/nvme0n1p2  104857600   52428800   52428800      50% /
tmpfs             1048576      10240    1038336       1% /tmp
devtmpfs             4096          0       4096       0% /dev
efivarfs              256         50        206      20% /sys/firmware/efi/efivars
/dev/loop0          65536      65536          0     100% /snap/core
/dev/nvme0n1p2  104857600   52428800   52428800      50% /home
/dev/nvme0n1p1     524288     104857     419431      20% /boot/efi
";
        let mounts_raw = "\
/dev/nvme0n1p2 / btrfs rw 0 0
tmpfs /tmp tmpfs rw 0 0
devtmpfs /dev devtmpfs rw 0 0
efivarfs /sys/firmware/efi/efivars efivarfs rw 0 0
/dev/loop0 /snap/core squashfs ro 0 0
/dev/nvme0n1p2 /home btrfs rw 0 0
/dev/nvme0n1p1 /boot/efi vfat rw 0 0
";
        let fs_map = parse_proc_mounts_fstypes(mounts_raw);
        let disks = parse_df_pk_output(df_sample, &fs_map);
        assert_eq!(disks.len(), 2);
        assert_eq!(disks[0].mount, "/");
        assert_eq!(disks[0].fs, "btrfs");
        assert_eq!(disks[1].mount, "/boot/efi");
        assert_eq!(disks[1].fs, "vfat");

        let psi = PsiSnapshot {
            supported: true,
            cpu: PsiWindow {
                some_avg10: 1.25,
                some_avg60: 0.50,
                full_avg10: 0.0,
                full_avg60: 0.0,
            },
            memory: PsiWindow::default(),
            io: PsiWindow::default(),
        };

        let frame = MonitorFrame {
            cpu_model: "AMD Ryzen 7".into(),
            cpu_threads: 12,
            cpu_usage_pct: 12.5,
            cpu_freq_mhz: 3600.0,
            load_avg: [1.05, 0.90, 0.80],
            uptime_secs: 12345,
            per_core_pct: vec![10.0, 15.0],
            cpu_temp_c: Some(45.2),
            package_power_watts: Some(8.42),
            fans: vec![("hp:fan1".into(), 2400)],
            mem_total_mib: 61999,
            mem_used_mib: 18000,
            mem_avail_mib: 43999,
            mem_cached_mib: 32000,
            mem_pct: 29.0,
            swap_total_mib: 61999,
            swap_used_mib: 0,
            swap_pct: 0.0,
            igpu_model: "AMD Radeon 780M".into(),
            gpu_usage_pct: 4,
            gpu_temp_c: Some(38.0),
            dgpu_present: true,
            dgpu_name: "NVIDIA GeForce RTX 4050 Laptop GPU".into(),
            dgpu_power_state: "Suspendida (D3cold)".into(),
            dgpu_usage_pct: 0,
            dgpu_temp_c: None,
            dgpu_vram_used_mib: 0,
            dgpu_vram_total_mib: Some(6144),
            dgpu_power_watts: Some(0.0),
            disk_read_kibs: 128.5,
            disk_write_kibs: 64.0,
            nvme_temp_c: Some(39.8),
            disks,
            net_rx_kibs: 12.3,
            net_tx_kibs: 4.5,
            net_rx_total_mib: 1024.5,
            net_tx_total_mib: 256.2,
            active_iface: "wlan0".into(),
            total_processes: 250,
            running_processes: 2,
            processes: vec![ProcessEntry {
                pid: 4242,
                name: "Web Content (1)".into(),
                cmdline: "/usr/lib/firefox --contentproc".into(),
                state: "S".into(),
                nice: 0,
                threads: 8,
                cpu_pct: 2.1,
                rss_mib: 150.4,
                vm_rss_mib: 210.0,
                mine: true,
                protected: false,
            }],
            power_profile: "balanced".into(),
            psi,
            health_score: 99,
            pressure_state: "optimal".into(),
            bottleneck: "none".into(),
            suggestions: Vec::new(),
        };

        let json_str = frame.to_json();
        let parsed = crate::codec::parse_json(&json_str).expect("valid monitor frame JSON");
        assert_eq!(
            parsed.get("active_iface").and_then(crate::codec::JsonValue::as_str),
            Some("wlan0")
        );
        assert_eq!(
            parsed.get("dgpu_power_state").and_then(crate::codec::JsonValue::as_str),
            Some("Suspendida (D3cold)")
        );
        assert_eq!(
            parsed.get("pressure_state").and_then(crate::codec::JsonValue::as_str),
            Some("optimal")
        );
        assert_eq!(
            parsed.get("power_profile").and_then(crate::codec::JsonValue::as_str),
            Some("balanced")
        );
    }

    #[test]
    fn test_parse_psi_file_full_and_cpu_some_only() {
        let mem_raw = "\
some avg10=1.75 avg60=0.80 avg300=0.10 total=3118210
full avg10=0.45 avg60=0.20 avg300=0.05 total=2583048
";
        let mem = parse_psi_file(mem_raw).expect("mem psi parsed");
        assert!((mem.some_avg10 - 1.75).abs() < 0.001);
        assert!((mem.some_avg60 - 0.80).abs() < 0.001);
        assert!((mem.full_avg10 - 0.45).abs() < 0.001);
        assert!((mem.full_avg60 - 0.20).abs() < 0.001);

        let cpu_raw = "some avg10=14.20 avg60=6.10 avg300=1.50 total=535167366\n";
        let cpu = parse_psi_file(cpu_raw).expect("cpu some-only psi parsed");
        assert!((cpu.some_avg10 - 14.20).abs() < 0.001);
        assert!((cpu.some_avg60 - 6.10).abs() < 0.001);
        assert_eq!(cpu.full_avg10, 0.0);
        assert_eq!(cpu.full_avg60, 0.0);

        assert!(parse_psi_file("invalid content").is_none());
    }

    #[test]
    fn test_evaluate_health_and_suggestions_optimal_vs_contended() {
        let idle_psi = PsiSnapshot {
            supported: true,
            cpu: PsiWindow::default(),
            memory: PsiWindow::default(),
            io: PsiWindow::default(),
        };
        let idle_procs = vec![ProcessEntry {
            pid: 500,
            name: "kitty".into(),
            cmdline: "kitty".into(),
            state: "S".into(),
            nice: 0,
            threads: 2,
            cpu_pct: 0.4,
            rss_mib: 60.0,
            vm_rss_mib: 90.0,
            mine: true,
            protected: false,
        }];
        let optimal = evaluate_health_and_suggestions(
            &idle_psi,
            2.0,
            Some(42.0),
            28.0,
            0.0,
            "balanced",
            &idle_procs,
        );
        assert_eq!(optimal.pressure_state, "optimal");
        assert!(optimal.health_score >= 95);
        assert!(optimal.suggestions.iter().all(|s| s.optional));

        let hot_psi = PsiSnapshot {
            supported: true,
            cpu: PsiWindow {
                some_avg10: 26.5,
                some_avg60: 15.0,
                full_avg10: 0.0,
                full_avg60: 0.0,
            },
            memory: PsiWindow {
                some_avg10: 3.2,
                some_avg60: 1.5,
                full_avg10: 0.8,
                full_avg60: 0.2,
            },
            io: PsiWindow::default(),
        };
        let busy_procs = vec![
            ProcessEntry {
                pid: 100,
                name: "Hyprland".into(),
                cmdline: "Hyprland".into(),
                state: "R".into(),
                nice: 0,
                threads: 4,
                cpu_pct: 35.0,
                rss_mib: 220.0,
                vm_rss_mib: 250.0,
                mine: true,
                protected: true,
            },
            ProcessEntry {
                pid: 101,
                name: "pipewire".into(),
                cmdline: "/usr/bin/pipewire".into(),
                state: "R".into(),
                nice: -11,
                threads: 2,
                cpu_pct: 22.0,
                rss_mib: 40.0,
                vm_rss_mib: 50.0,
                mine: true,
                protected: false,
            },
            ProcessEntry {
                pid: 102,
                name: "quickshell".into(),
                cmdline: "qs -c nimbo".into(),
                state: "S".into(),
                nice: 0,
                threads: 10,
                cpu_pct: 3.0,
                rss_mib: 380.0,
                vm_rss_mib: 420.0,
                mine: true,
                protected: true,
            },
            ProcessEntry {
                pid: 103,
                name: "nimbo".into(),
                cmdline: "nimbo monitor stream".into(),
                state: "R".into(),
                nice: 0,
                threads: 1,
                cpu_pct: 20.0,
                rss_mib: 10.0,
                vm_rss_mib: 15.0,
                mine: true,
                protected: false,
            },
            ProcessEntry {
                pid: 2001,
                name: "rustc".into(),
                cmdline: "rustc --edition 2024".into(),
                state: "R".into(),
                nice: 0,
                threads: 8,
                cpu_pct: 68.0,
                rss_mib: 920.0,
                vm_rss_mib: 980.0,
                mine: true,
                protected: false,
            },
            ProcessEntry {
                pid: 2002,
                name: "electron-idle".into(),
                cmdline: "/usr/bin/electron".into(),
                state: "S".into(),
                nice: 0,
                threads: 6,
                cpu_pct: 0.3,
                rss_mib: 1150.0,
                vm_rss_mib: 1300.0,
                mine: true,
                protected: false,
            },
        ];

        assert!(is_session_critical_process_name("pipewire"));
        assert!(is_session_critical_process_name("Hyprland"));
        assert!(is_session_critical_process_name("nimbo"));

        let contended = evaluate_health_and_suggestions(
            &hot_psi,
            88.0,
            Some(74.0),
            87.0,
            10.0,
            "power-saver",
            &busy_procs,
        );
        assert_eq!(contended.pressure_state, "critical");
        assert!(contended.health_score < 70);

        let active: Vec<&SmartSuggestion> =
            contended.suggestions.iter().filter(|s| !s.optional).collect();
        assert!(active.iter().any(|s| s.action == "power-profile" && s.target_value == "balanced"));
        assert!(active.iter().any(|s| s.action == "eco" && s.pid == 2001));
        assert!(active.iter().any(|s| s.action == "term" && s.pid == 2002));
        for forbidden_pid in [100u32, 101, 102, 103] {
            assert!(
                contended.suggestions.iter().all(|s| s.pid != forbidden_pid),
                "No debe sugerir sobre proceso crítico/protegido PID {forbidden_pid}"
            );
        }
    }

    #[test]
    fn test_parse_monitor_optimize_cli_args() {
        assert_eq!(
            parse_monitor_args(&["optimize".into()]).expect("default analyze"),
            MonitorCommand::Optimize(OptimizeAction::Analyze)
        );
        assert_eq!(
            parse_monitor_args(&[
                "opt".into(),
                "--action".into(),
                "eco".into(),
                "--pid".into(),
                "42".into(),
                "--nice".into(),
                "12".into()
            ])
            .expect("opt eco"),
            MonitorCommand::Optimize(OptimizeAction::Eco { pid: 42, nice: 12 })
        );
        assert_eq!(
            parse_monitor_args(&[
                "opt".into(),
                "--action=restore".into(),
                "--pid=42".into(),
                "--nice".into(),
                "-5".into()
            ])
            .expect("opt restore negative nice"),
            MonitorCommand::Optimize(OptimizeAction::Restore { pid: 42, nice: -5 })
        );
        assert_eq!(
            parse_monitor_args(&[
                "opt".into(),
                "--action".into(),
                "power-profile".into(),
                "--value".into(),
                "balanced".into()
            ])
            .expect("opt power-profile"),
            MonitorCommand::Optimize(OptimizeAction::PowerProfile {
                profile: "balanced".into()
            })
        );

        assert!(
            parse_monitor_args(&[
                "opt".into(),
                "--action".into(),
                "eco".into(),
                "--pid".into(),
                "42".into(),
                "--nice".into(),
                "0".into()
            ])
            .is_err()
        );
        assert!(
            parse_monitor_args(&[
                "opt".into(),
                "--action".into(),
                "restore".into(),
                "--pid".into(),
                "42".into(),
                "--nice".into(),
                "-12".into()
            ])
            .is_err()
        );
        assert!(
            parse_monitor_args(&[
                "opt".into(),
                "--action".into(),
                "power-profile".into(),
                "--value".into(),
                "turbo".into()
            ])
            .is_err()
        );
    }
}
