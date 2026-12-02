use std::collections::BTreeMap;
use std::fs;
use std::io::Write;
use std::os::unix::fs::{MetadataExt, OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::OnceLock;
use std::time::{SystemTime, UNIX_EPOCH};

use crate::codec::{JsonValue, json_escape, parse_json};

/// Binarios rastreados en la caché de capacidades de arranque (TRIZ #5).
pub const TRACKED_BINARIES: &[&str] = &[
    "waywallen",
    "awww",
    "swww",
    "matugen",
    "sqlite3",
    "magick",
    "rsvg-convert",
    "wl-copy",
    "cliphist",
    "hyprsunset",
    "nbfc",
    "tesseract",
    "zbarimg",
];

const WAYWALLEN_OPT_FALLBACK: &str = "/opt/waywallen-bin/usr/bin/waywallen";

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BinaryCap {
    pub name: String,
    pub available: bool,
    pub path: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CapabilityReport {
    pub fingerprint: String,
    pub cache_path: PathBuf,
    pub cache_hit: bool,
    pub generated_at: u64,
    pub wl_copy_sensitive: bool,
    pub binaries: BTreeMap<String, BinaryCap>,
}

impl CapabilityReport {
    pub fn has(&self, bin: &str) -> bool {
        self.binaries.get(bin).is_some_and(|b| b.available)
    }

    pub fn static_wallpaper_daemon(&self) -> Option<&'static str> {
        if self.has("awww") {
            Some("awww")
        } else if self.has("swww") {
            Some("swww")
        } else {
            None
        }
    }

    /// Serializa el payload persistible en `$XDG_RUNTIME_DIR/nimbo/caps.json`.
    pub fn to_cache_json(&self) -> String {
        self.format_json(false)
    }

    /// Serializa la salida pública para `nimbo caps --json`.
    pub fn to_cli_json(&self) -> String {
        self.format_json(true)
    }

    fn format_json(&self, include_runtime_meta: bool) -> String {
        let bins_json = self
            .binaries
            .values()
            .map(|b| {
                let path_json = b
                    .path
                    .as_ref()
                    .map(|p| format!("\"{}\"", json_escape(p)))
                    .unwrap_or_else(|| "null".to_string());
                format!(
                    "\"{}\":{{\"available\":{},\"path\":{}}}",
                    json_escape(&b.name),
                    b.available,
                    path_json
                )
            })
            .collect::<Vec<_>>()
            .join(",");

        let static_daemon_json = self
            .static_wallpaper_daemon()
            .map(|d| format!("\"{}\"", json_escape(d)))
            .unwrap_or_else(|| "null".to_string());

        let features_json = format!(
            "{{\"waywallen\":{},\"static_wallpaper_daemon\":{},\"wl_copy_sensitive\":{},\"matugen\":{},\"palette_raster\":{},\"palette_svg\":{},\"clipboard\":{},\"night_light\":{},\"fan_control\":{},\"ocr\":{},\"qr_decode\":{}}}",
            self.has("waywallen"),
            static_daemon_json,
            self.wl_copy_sensitive,
            self.has("matugen"),
            self.has("magick"),
            self.has("rsvg-convert") && self.has("magick"),
            self.has("cliphist") && self.has("wl-copy"),
            self.has("hyprsunset"),
            self.has("nbfc"),
            self.has("tesseract"),
            self.has("zbarimg"),
        );

        if include_runtime_meta {
            format!(
                "{{\"fingerprint\":\"{}\",\"cache_path\":\"{}\",\"cache_hit\":{},\"generated_at\":{},\"wl_copy_sensitive\":{},\"features\":{},\"binaries\":{{{}}}}}",
                json_escape(&self.fingerprint),
                json_escape(&self.cache_path.to_string_lossy()),
                self.cache_hit,
                self.generated_at,
                self.wl_copy_sensitive,
                features_json,
                bins_json,
            )
        } else {
            format!(
                "{{\"fingerprint\":\"{}\",\"generated_at\":{},\"wl_copy_sensitive\":{},\"binaries\":{{{}}}}}",
                json_escape(&self.fingerprint),
                self.generated_at,
                self.wl_copy_sensitive,
                bins_json,
            )
        }
    }

    fn from_cached_json(raw: &str, cache_path: &Path) -> Option<Self> {
        let val = parse_json(raw).ok()?;
        let fingerprint = val.get("fingerprint")?.as_str()?.to_string();
        let generated_at = val
            .get("generated_at")
            .and_then(JsonValue::as_f64)
            .map(|n| n.max(0.0) as u64)
            .unwrap_or(0);
        let wl_copy_sensitive = val.get("wl_copy_sensitive")?.as_bool()?;
        let bins_obj = val.get("binaries")?.as_object()?;

        let mut binaries = BTreeMap::new();
        for &expected in TRACKED_BINARIES {
            let item = bins_obj.get(expected)?;
            let available = item.get("available")?.as_bool()?;
            let path = match item.get("path") {
                Some(JsonValue::Str(s)) => Some(s.clone()),
                Some(JsonValue::Null) | None => None,
                _ => return None,
            };
            binaries.insert(
                expected.to_string(),
                BinaryCap {
                    name: expected.to_string(),
                    available,
                    path,
                },
            );
        }

        Some(Self {
            fingerprint,
            cache_path: cache_path.to_path_buf(),
            cache_hit: true,
            generated_at,
            wl_copy_sensitive,
            binaries,
        })
    }
}

pub fn runtime_nimbo_dir() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_RUNTIME_DIR")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg).join("nimbo");
    }
    let uid = current_uid();
    let run_user = PathBuf::from(format!("/run/user/{uid}"));
    if run_user.is_dir() {
        return run_user.join("nimbo");
    }
    std::env::temp_dir().join(format!("nimbo-{uid}"))
}

pub fn default_caps_cache_path() -> PathBuf {
    runtime_nimbo_dir().join("caps.json")
}

fn current_uid() -> u32 {
    fs::metadata("/proc/self")
        .map(|m| m.uid())
        .unwrap_or(1000)
}

/// Calcula una huella determinista FNV-1a de 64 bits sobre la cadena exacta `$PATH`
/// más los `mtime` (segundos + nanosegundos) de cada directorio listado en `$PATH`.
pub fn compute_path_fingerprint(path_env: &str, extra_dirs: &[&Path]) -> String {
    let mut hash: u64 = 0xcbf29ce484222325;
    let fnv_mix = |h: &mut u64, bytes: &[u8]| {
        for &b in bytes {
            *h ^= b as u64;
            *h = h.wrapping_mul(0x100000001b3);
        }
    };

    fnv_mix(&mut hash, b"nimbo-caps-v1|");
    fnv_mix(&mut hash, path_env.as_bytes());
    fnv_mix(&mut hash, b"|");

    for dir_str in path_env.split(':').filter(|s| !s.is_empty()) {
        hash_dir_mtime(&mut hash, Path::new(dir_str), &fnv_mix);
    }
    for &extra in extra_dirs {
        hash_dir_mtime(&mut hash, extra, &fnv_mix);
    }

    format!("{hash:016x}")
}

fn hash_dir_mtime<F: Fn(&mut u64, &[u8])>(hash: &mut u64, dir: &Path, mix: &F) {
    mix(hash, dir.to_string_lossy().as_bytes());
    if let Ok(meta) = fs::metadata(dir) {
        let (secs, nanos) = meta
            .modified()
            .ok()
            .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
            .map(|d| (d.as_secs(), d.subsec_nanos()))
            .unwrap_or((0, 0));
        mix(hash, &secs.to_le_bytes());
        mix(hash, &nanos.to_le_bytes());
    } else {
        mix(hash, &[0xff]);
    }
    mix(hash, b";");
}

fn is_executable_file(path: &Path) -> bool {
    if let Ok(meta) = fs::metadata(path) {
        meta.is_file() && (meta.permissions().mode() & 0o111 != 0)
    } else {
        false
    }
}

pub fn resolve_binary_in_path(binary: &str, path_env: &str) -> Option<PathBuf> {
    for dir in path_env.split(':').filter(|s| !s.is_empty()) {
        let candidate = Path::new(dir).join(binary);
        if is_executable_file(&candidate) {
            return Some(candidate);
        }
    }
    if binary == "waywallen" {
        let opt = Path::new(WAYWALLEN_OPT_FALLBACK);
        if is_executable_file(opt) {
            return Some(opt.to_path_buf());
        }
    }
    None
}

fn probe_wl_copy_sensitive(wl_copy_path: &Path) -> bool {
    let Ok(out) = Command::new(wl_copy_path)
        .arg("--help")
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .output()
    else {
        return false;
    };
    let stdout = String::from_utf8_lossy(&out.stdout);
    let stderr = String::from_utf8_lossy(&out.stderr);
    stdout.contains("--sensitive") || stderr.contains("--sensitive")
}

pub fn load_or_probe_caps_at(
    cache_path: &Path,
    path_env: &str,
    force_refresh: bool,
) -> CapabilityReport {
    let opt_dir = Path::new("/opt/waywallen-bin/usr/bin");
    let fingerprint = compute_path_fingerprint(path_env, &[opt_dir]);

    if !force_refresh
        && let Ok(raw) = fs::read_to_string(cache_path)
        && let Some(cached) = CapabilityReport::from_cached_json(&raw, cache_path)
        && cached.fingerprint == fingerprint
    {
        return cached;
    }

    let mut binaries = BTreeMap::new();
    for &bin in TRACKED_BINARIES {
        let resolved = resolve_binary_in_path(bin, path_env);
        binaries.insert(
            bin.to_string(),
            BinaryCap {
                name: bin.to_string(),
                available: resolved.is_some(),
                path: resolved.map(|p| p.to_string_lossy().into_owned()),
            },
        );
    }

    let wl_copy_sensitive = binaries
        .get("wl-copy")
        .and_then(|b| b.path.as_deref())
        .is_some_and(|p| probe_wl_copy_sensitive(Path::new(p)));

    let generated_at = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);

    let report = CapabilityReport {
        fingerprint,
        cache_path: cache_path.to_path_buf(),
        cache_hit: false,
        generated_at,
        wl_copy_sensitive,
        binaries,
    };

    write_caps_cache_atomic(cache_path, &report.to_cache_json());
    report
}

fn write_caps_cache_atomic(cache_path: &Path, json_body: &str) {
    let Some(parent) = cache_path.parent() else {
        return;
    };
    if fs::create_dir_all(parent).is_err() {
        return;
    }
    let _ = fs::set_permissions(parent, fs::Permissions::from_mode(0o700));

    let tmp_path = PathBuf::from(format!(
        "{}.tmp.{}",
        cache_path.display(),
        std::process::id()
    ));
    let open_res = fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o600)
        .open(&tmp_path);
    if let Ok(mut f) = open_res {
        if f.write_all(json_body.as_bytes())
            .and_then(|()| f.write_all(b"\n"))
            .and_then(|()| f.sync_all())
            .is_ok()
        {
            drop(f);
            let _ = fs::rename(&tmp_path, cache_path);
        } else {
            let _ = fs::remove_file(&tmp_path);
        }
    }
}

pub fn load_caps(force_refresh: bool) -> CapabilityReport {
    let path_env = std::env::var("PATH").unwrap_or_default();
    let cache_path = default_caps_cache_path();
    load_or_probe_caps_at(&cache_path, &path_env, force_refresh)
}

/// Caché en memoria por proceso respaldada por `$XDG_RUNTIME_DIR/nimbo/caps.json`
/// para consultas ultrarrápidas (`0` syscalls repetidas dentro de una misma invocación).
pub fn cached_tracked_binary_exists(binary: &str) -> Option<bool> {
    if !TRACKED_BINARIES.contains(&binary) {
        return None;
    }
    static MEM_CAPS: OnceLock<CapabilityReport> = OnceLock::new();
    let caps = MEM_CAPS.get_or_init(|| load_caps(false));
    Some(caps.has(binary))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn make_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = std::env::temp_dir().join(format!(
            "nimbo-caps-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).expect("create temp dir");
        dir
    }

    #[test]
    fn test_caps_cache_hit_and_mtime_invalidation() {
        let root = make_temp_dir("mtime-invalidation");
        let bin_dir = root.join("bin");
        fs::create_dir_all(&bin_dir).unwrap();
        let cache_file = root.join("runtime/caps.json");

        // Crear un binario ejecutable simulado `awww` y un `wl-copy` que soporte `--sensitive`
        let fake_awww = bin_dir.join("awww");
        fs::write(&fake_awww, "#!/bin/sh\nexit 0\n").unwrap();
        fs::set_permissions(&fake_awww, fs::Permissions::from_mode(0o755)).unwrap();

        let fake_wl_copy = bin_dir.join("wl-copy");
        fs::write(&fake_wl_copy, "#!/bin/sh\necho '  --sensitive  hint'\n").unwrap();
        fs::set_permissions(&fake_wl_copy, fs::Permissions::from_mode(0o755)).unwrap();

        let path_env = bin_dir.to_string_lossy().into_owned();

        // 1. Primera carga -> miss (escribe caps.json)
        let r1 = load_or_probe_caps_at(&cache_file, &path_env, false);
        assert!(!r1.cache_hit);
        assert!(r1.has("awww"));
        assert!(!r1.has("matugen"));
        assert!(r1.wl_copy_sensitive);
        assert!(cache_file.is_file());

        // 2. Segunda carga sin cambios en $PATH ni mtime -> hit instantáneo
        let r2 = load_or_probe_caps_at(&cache_file, &path_env, false);
        assert!(r2.cache_hit);
        assert_eq!(r2.fingerprint, r1.fingerprint);
        assert!(r2.has("awww"));
        assert!(r2.wl_copy_sensitive);

        // Validar JSON CLI conforme a RFC 8259
        let cli_json = r2.to_cli_json();
        let parsed = parse_json(&cli_json).expect("valid caps cli json");
        assert_eq!(parsed.get("cache_hit").and_then(JsonValue::as_bool), Some(true));
        assert_eq!(
            parsed.get("wl_copy_sensitive").and_then(JsonValue::as_bool),
            Some(true)
        );

        // 3. Añadir un nuevo binario en bin_dir altera mtime del directorio -> invalida caché automáticamente
        std::thread::sleep(std::time::Duration::from_millis(15));
        let fake_matugen = bin_dir.join("matugen");
        fs::write(&fake_matugen, "#!/bin/sh\nexit 0\n").unwrap();
        fs::set_permissions(&fake_matugen, fs::Permissions::from_mode(0o755)).unwrap();

        let r3 = load_or_probe_caps_at(&cache_file, &path_env, false);
        assert!(!r3.cache_hit);
        assert_ne!(r3.fingerprint, r1.fingerprint);
        assert!(r3.has("matugen"));

        // 4. Refresh explícito fuerza re-sondeo incluso con mismo mtime
        let r4 = load_or_probe_caps_at(&cache_file, &path_env, true);
        assert!(!r4.cache_hit);

        let _ = fs::remove_dir_all(&root);
    }
}
