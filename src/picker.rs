use std::collections::BTreeSet;
use std::fmt::Write as FmtWrite;
use std::fs;
use std::io::Write;
use std::os::unix::fs::{MetadataExt, OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::thread;

use crate::codec::{JsonValue, json_escape, parse_json};
use crate::linker::expand_home;
use crate::system::which_exists;

const MAX_PARALLEL_IMAGE_DECODES: usize = 24;
const DEFAULT_RECENT_EMOJIS: &[&str] = &["🔥", "✨", "❤️", "👍", "🚀", "✅", "⚡", "🎯"];

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ClipboardItem {
    pub id: String,
    pub num_id: u64,
    pub raw: String,
    pub preview: String,
    pub is_image: bool,
    pub is_url: bool,
    pub is_color: bool,
    pub is_code: bool,
    pub kind: &'static str,
    pub thumb_path: String,
    pub pinned: bool,
}

impl ClipboardItem {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"id\":\"{}\",\"numId\":{},\"raw\":\"{}\",\"preview\":\"{}\",\"text\":\"{}\",\"fullText\":\"{}\",\"kind\":\"{}\",\"isImage\":{},\"isUrl\":{},\"isColor\":{},\"isCode\":{},\"thumbPath\":\"{}\",\"imagePath\":\"{}\",\"pinned\":{},\"isPinned\":{}}}",
            json_escape(&self.id),
            self.num_id,
            json_escape(&self.raw),
            json_escape(&self.preview),
            json_escape(&self.preview),
            json_escape(&self.preview),
            json_escape(self.kind),
            self.is_image,
            self.is_url,
            self.is_color,
            self.is_code,
            json_escape(&self.thumb_path),
            json_escape(&self.thumb_path),
            self.pinned,
            self.pinned,
        )
    }
}

#[derive(Debug, Clone)]
pub struct ClipboardReport {
    pub thumb_dir: PathBuf,
    pub decoded_now: usize,
    pub items: Vec<ClipboardItem>,
}

impl ClipboardReport {
    pub fn to_json(&self) -> String {
        let arr = self
            .items
            .iter()
            .map(ClipboardItem::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"count\":{},\"decoded_now\":{},\"thumb_dir\":\"{}\",\"items\":[{}]}}",
            self.items.len(),
            self.decoded_now,
            json_escape(&self.thumb_dir.to_string_lossy()),
            arr
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EmojiItem {
    pub ch: String,
    pub name: String,
    pub codepoint: String,
    pub recent: bool,
}

impl EmojiItem {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"char\":\"{}\",\"name\":\"{}\",\"codepoint\":\"{}\",\"recent\":{},\"isPinned\":{}}}",
            json_escape(&self.ch),
            json_escape(&self.name),
            json_escape(&self.codepoint),
            self.recent,
            self.recent,
        )
    }
}

#[derive(Debug, Clone)]
pub struct EmojiReport {
    pub query: String,
    pub recent: Vec<String>,
    pub items: Vec<EmojiItem>,
}

impl EmojiReport {
    pub fn to_json(&self) -> String {
        let recent_json = self
            .recent
            .iter()
            .map(|r| format!("\"{}\"", json_escape(r)))
            .collect::<Vec<_>>()
            .join(",");
        let items_json = self
            .items
            .iter()
            .map(EmojiItem::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"query\":\"{}\",\"count\":{},\"recent\":[{}],\"items\":[{}]}}",
            json_escape(&self.query),
            self.items.len(),
            recent_json,
            items_json,
        )
    }
}

pub fn clip_thumbs_dir() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_RUNTIME_DIR")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg).join("nimbo/clip-thumbs");
    }
    let uid = fs::metadata("/proc/self")
        .map(|m| m.uid())
        .unwrap_or(1000);
    let run_user = PathBuf::from(format!("/run/user/{uid}"));
    if run_user.is_dir() {
        return run_user.join("nimbo/clip-thumbs");
    }
    std::env::temp_dir().join(format!("nimbo-{uid}/clip-thumbs"))
}

pub fn session_json_path() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_STATE_HOME")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg).join("nimbo/session.json");
    }
    expand_home("~/.local/state/nimbo/session.json")
}

/// Paridad exacta con `NimboTheme.qml`:
/// `encodeURIComponent(String(preview || "").trim().slice(0, 140)).replace(/\|/g, "%7C")`
/// incluyendo corte por unidades UTF-16 (`.slice(0, 140)` en JS).
pub fn normalize_js_pin_key(preview: &str) -> String {
    let trimmed = preview.trim();
    if trimmed.is_empty() {
        return String::new();
    }

    // Reproducir String.prototype.slice(0, 140) sobre unidades UTF-16 sin partir pares subrogados válidos
    let mut utf16_units = 0usize;
    let mut byte_end = 0usize;
    for ch in trimmed.chars() {
        let len16 = ch.len_utf16();
        if utf16_units + len16 > 140 {
            break;
        }
        utf16_units += len16;
        byte_end += ch.len_utf8();
    }
    let sliced = &trimmed[..byte_end];

    let mut out = String::with_capacity(sliced.len() + 16);
    for b in sliced.as_bytes() {
        // Caracteres no escapados por encodeURIComponent en ECMAScript:
        // A-Z a-z 0-9 - _ . ! ~ * ' ( )
        let unescaped = b.is_ascii_alphanumeric()
            || matches!(
                *b,
                b'-' | b'_' | b'.' | b'!' | b'~' | b'*' | b'\'' | b'(' | b')'
            );
        if unescaped {
            out.push(*b as char);
        } else {
            let _ = write!(out, "%{b:02X}");
        }
    }
    out
}

pub fn load_session_pins_and_emojis(session_path: &Path) -> (BTreeSet<String>, Vec<String>) {
    let mut pins = BTreeSet::new();
    let mut recent: Vec<String> = DEFAULT_RECENT_EMOJIS
        .iter()
        .map(|s| (*s).to_string())
        .collect();

    let Ok(raw) = fs::read_to_string(session_path) else {
        return (pins, recent);
    };
    let Ok(val) = parse_json(&raw) else {
        return (pins, recent);
    };

    if let Some(pinned_val) = val.get("pinned") {
        match pinned_val {
            JsonValue::Str(s) => {
                for part in s.split('|').map(str::trim).filter(|p| !p.is_empty()) {
                    pins.insert(part.to_string());
                }
            }
            JsonValue::Array(arr) => {
                for item in arr {
                    if let Some(s) = item.as_str() {
                        let t = s.trim();
                        if !t.is_empty() {
                            pins.insert(t.to_string());
                            pins.insert(normalize_js_pin_key(t));
                        }
                    }
                }
            }
            _ => {}
        }
    }

    if let Some(rec_val) = val.get("recent_emojis") {
        let mut parsed_recent = Vec::new();
        match rec_val {
            JsonValue::Str(s) => {
                for part in s.split(',').map(str::trim).filter(|p| !p.is_empty()) {
                    if !parsed_recent.iter().any(|e| e == part) {
                        parsed_recent.push(part.to_string());
                    }
                }
            }
            JsonValue::Array(arr) => {
                for item in arr {
                    if let Some(s) = item.as_str() {
                        let t = s.trim();
                        if !t.is_empty() && !parsed_recent.iter().any(|e| e == t) {
                            parsed_recent.push(t.to_string());
                        }
                    }
                }
            }
            _ => {}
        }
        if !parsed_recent.is_empty() {
            recent = parsed_recent;
        }
    }

    (pins, recent)
}

pub fn is_binary_image_summary(summary: &str) -> bool {
    let low = summary.trim().to_ascii_lowercase();
    if !low.starts_with("[[ binary data") {
        return false;
    }
    low.contains(" png")
        || low.contains(" jpg")
        || low.contains(" jpeg")
        || low.contains(" webp")
        || low.contains(" gif")
        || low.contains(" bmp")
        || low.contains(" svg")
        || low.contains(" avif")
        || low.contains(" tiff")
        || low.contains("image/")
}

fn sanitize_clip_id(id: &str) -> String {
    id.chars()
        .filter(|c| c.is_ascii_alphanumeric() || matches!(*c, '.' | '_' | '-'))
        .collect()
}

fn is_hex_color_token(s: &str) -> bool {
    let Some(hex) = s.strip_prefix('#') else {
        return false;
    };
    (hex.len() == 6 || hex.len() == 8) && hex.chars().all(|c| c.is_ascii_hexdigit())
}

fn is_url_token(s: &str) -> bool {
    let low = s.to_ascii_lowercase();
    (low.starts_with("http://") || low.starts_with("https://"))
        && !s.chars().any(char::is_whitespace)
}

fn is_code_like(preview: &str) -> bool {
    preview.contains('{')
        || preview.contains(';')
        || preview.contains("fn ")
        || preview.contains("function ")
        || preview.contains("const ")
        || preview.contains("import ")
        || preview.contains("sudo ")
        || preview.contains("git ")
        || preview.contains("cargo ")
}

fn decode_cliphist_line_to_file(raw_line: &str, out_path: &Path, job_idx: usize) -> bool {
    let Ok(mut child) = Command::new("cliphist")
        .arg("decode")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
    else {
        return false;
    };

    if let Some(mut stdin) = child.stdin.take() {
        let _ = stdin.write_all(raw_line.as_bytes());
        let _ = stdin.write_all(b"\n");
    }

    let Ok(out) = child.wait_with_output() else {
        return false;
    };
    if !out.status.success() || out.stdout.is_empty() {
        return false;
    }

    let tmp_path = PathBuf::from(format!(
        "{}.tmp.{}.{}",
        out_path.display(),
        std::process::id(),
        job_idx
    ));
    let open_res = fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o600)
        .open(&tmp_path);
    if let Ok(mut f) = open_res {
        if f.write_all(&out.stdout).is_ok() {
            drop(f);
            if fs::rename(&tmp_path, out_path).is_ok() {
                return true;
            }
        }
        let _ = fs::remove_file(&tmp_path);
    }
    false
}

pub fn parse_cliphist_lines(
    raw_list: &str,
    limit: usize,
    pins: &BTreeSet<String>,
    thumb_dir: &Path,
) -> (Vec<ClipboardItem>, Vec<(usize, String, PathBuf)>) {
    let mut items = Vec::new();
    let mut pending_decodes = Vec::new();
    let mut seen_images = 0usize;

    for line in raw_list.lines() {
        if items.len() >= limit {
            break;
        }
        let Some((id_raw, summary_raw)) = line.split_once('\t') else {
            continue;
        };
        let id = id_raw.trim().to_string();
        if id.is_empty() {
            continue;
        }
        let num_id = id.parse::<u64>().unwrap_or(0);
        let preview = summary_raw.to_string();
        let clean = preview.split_whitespace().collect::<Vec<_>>().join(" ");

        let is_image = is_binary_image_summary(&preview);
        let is_url = !is_image && is_url_token(&clean);
        let is_color = !is_image && !is_url && is_hex_color_token(&clean);
        let is_code = !is_image && !is_url && !is_color && is_code_like(&preview);
        let kind = if is_image {
            "image"
        } else if is_url {
            "url"
        } else if is_color {
            "color"
        } else if is_code {
            "code"
        } else {
            "text"
        };

        let pin_key = normalize_js_pin_key(&preview);
        let pinned = (!pin_key.is_empty() && pins.contains(&pin_key))
            || pins.contains(preview.trim())
            || pins.contains(&id);

        let mut thumb_path = String::new();
        if is_image {
            let safe_id = sanitize_clip_id(&id);
            if !safe_id.is_empty() {
                let candidate = thumb_dir.join(format!("{safe_id}.png"));
                if fs::metadata(&candidate).is_ok_and(|m| m.is_file() && m.len() > 0) {
                    thumb_path = candidate.to_string_lossy().into_owned();
                } else if seen_images < MAX_PARALLEL_IMAGE_DECODES {
                    let item_idx = items.len();
                    pending_decodes.push((item_idx, line.to_string(), candidate));
                }
            }
            seen_images += 1;
        }

        items.push(ClipboardItem {
            id,
            num_id,
            raw: line.to_string(),
            preview,
            is_image,
            is_url,
            is_color,
            is_code,
            kind,
            thumb_path,
            pinned,
        });
    }

    (items, pending_decodes)
}

pub fn load_clipboard(limit: usize) -> ClipboardReport {
    let thumb_dir = clip_thumbs_dir();
    let _ = fs::create_dir_all(&thumb_dir);
    let _ = fs::set_permissions(&thumb_dir, fs::Permissions::from_mode(0o700));

    let (pins, _) = load_session_pins_and_emojis(&session_json_path());

    let raw_list = if which_exists("cliphist")
        && let Ok(out) = Command::new("cliphist")
            .arg("list")
            .stderr(Stdio::null())
            .output()
        && out.status.success()
    {
        String::from_utf8_lossy(&out.stdout).into_owned()
    } else {
        String::new()
    };

    let (mut items, pending_decodes) =
        parse_cliphist_lines(&raw_list, limit.max(1), &pins, &thumb_dir);

    let mut decoded_now = 0usize;
    if !pending_decodes.is_empty() {
        let workers = pending_decodes.len().clamp(1, 6);
        let chunk_size = pending_decodes.len().div_ceil(workers);
        let mut results: Vec<(usize, PathBuf)> = Vec::new();

        thread::scope(|s| {
            let mut handles = Vec::new();
            for (chunk_idx, chunk) in pending_decodes.chunks(chunk_size).enumerate() {
                handles.push(s.spawn(move || {
                    let mut local = Vec::new();
                    for (local_i, (item_idx, raw_line, out_file)) in chunk.iter().enumerate() {
                        let job_id = chunk_idx * 64 + local_i;
                        if decode_cliphist_line_to_file(raw_line, out_file, job_id) {
                            local.push((*item_idx, out_file.clone()));
                        }
                    }
                    local
                }));
            }
            for h in handles {
                if let Ok(done) = h.join() {
                    results.extend(done);
                }
            }
        });

        decoded_now = results.len();
        for (idx, path) in results {
            if let Some(it) = items.get_mut(idx) {
                it.thumb_path = path.to_string_lossy().into_owned();
            }
        }
    }

    ClipboardReport {
        thumb_dir,
        decoded_now,
        items,
    }
}

fn fold_spanish_accents(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for ch in s.chars() {
        for low in ch.to_lowercase() {
            match low {
                'á' | 'à' | 'ä' | 'â' => out.push('a'),
                'é' | 'è' | 'ë' | 'ê' => out.push('e'),
                'í' | 'ì' | 'ï' | 'î' => out.push('i'),
                'ó' | 'ò' | 'ö' | 'ô' => out.push('o'),
                'ú' | 'ù' | 'ü' | 'û' => out.push('u'),
                'ñ' => out.push('n'),
                other => out.push(other),
            }
        }
    }
    out
}

/// Sinónimos español -> inglés para consultas naturales sobre el catálogo CLDR (`emojis.txt`).
fn spanish_emoji_synonyms(token: &str) -> &'static [&'static str] {
    match token {
        "fuego" | "llama" | "ardiente" => &["fire", "flame"],
        "corazon" | "amor" => &["heart", "love"],
        "sonrisa" | "feliz" | "alegre" => &["smile", "smiling", "happy", "grin"],
        "risa" | "reir" | "carcajada" => &["laugh", "rofl", "joy", "haha"],
        "cara" | "rostro" => &["face"],
        "triste" | "llorar" => &["sad", "cry", "tear"],
        "mano" | "manos" => &["hand", "hands", "wave", "clap"],
        "pulgar" | "bien" => &["thumbs", "ok"],
        "flecha" | "flechas" => &["arrow", "arrows"],
        "estrella" | "brillo" | "destello" => &["star", "sparkles", "sparkle", "glow"],
        "cohete" | "nave" => &["rocket", "space"],
        "rayo" | "trueno" | "energia" => &["zap", "lightning", "high voltage", "bolt"],
        "sol" => &["sun", "sunny"],
        "luna" | "noche" => &["moon", "crescent", "night"],
        "lluvia" | "agua" | "gota" => &["rain", "water", "droplet"],
        "nieve" | "frio" => &["snow", "snowflake", "cold"],
        "ojo" | "ojos" | "mirada" => &["eye", "eyes"],
        "gato" | "michi" => &["cat", "kitten"],
        "perro" => &["dog", "puppy"],
        "zorro" => &["fox"],
        "musica" | "cancion" => &["music", "musical", "note"],
        "fiesta" | "celebracion" => &["party", "tada", "celebration", "confetti"],
        "calavera" | "muerte" => &["skull"],
        "fantasma" => &["ghost"],
        "robot" => &["robot"],
        "check" | "listo" | "correcto" => &["check", "mark"],
        "alerta" | "advertencia" => &["warning", "alert"],
        "reloj" | "tiempo" | "hora" => &["clock", "watch", "hourglass", "time"],
        "carpeta" | "archivo" => &["folder", "file"],
        "candado" | "seguridad" => &["lock", "key", "shield"],
        "cafe" => &["coffee"],
        "flor" | "rosa" => &["flower", "rose", "blossom"],
        "bandera" => &["flag"],
        _ => &[],
    }
}

fn format_codepoint(ch_str: &str) -> String {
    if let Some(first) = ch_str.chars().next() {
        format!("U+{:04X}", first as u32)
    } else {
        "UNICODE".to_string()
    }
}

pub fn search_emojis_in_text(
    emojis_raw: &str,
    recent_list: &[String],
    query: Option<&str>,
    limit: usize,
) -> Vec<EmojiItem> {
    let cap = limit.max(1);
    let q_clean = fold_spanish_accents(query.unwrap_or("").trim());
    let query_tokens: Vec<&str> = q_clean.split_whitespace().filter(|t| !t.is_empty()).collect();

    let recent_set: BTreeSet<&str> = recent_list.iter().map(String::as_str).collect();

    if query_tokens.is_empty() {
        let mut primary = Vec::new();
        let mut special = Vec::new();
        for (line_idx, raw_line) in emojis_raw.lines().enumerate() {
            let trimmed = raw_line.trim();
            if trimmed.is_empty() {
                continue;
            }
            let (ch_part, name_part) = match trimmed.split_once(' ') {
                Some((c, rest)) => (c.trim(), rest.trim()),
                None => (trimmed, trimmed),
            };
            if ch_part.is_empty() {
                continue;
            }
            let item = EmojiItem {
                ch: ch_part.to_string(),
                name: name_part.to_string(),
                codepoint: format_codepoint(ch_part),
                recent: recent_set.contains(ch_part),
            };
            if line_idx < 49 {
                special.push(item);
            } else {
                primary.push(item);
                if primary.len() >= cap {
                    break;
                }
            }
        }
        return primary.into_iter().chain(special).take(cap).collect();
    }

    let mut scored: Vec<(u8, usize, EmojiItem)> = Vec::new();
    for (line_idx, raw_line) in emojis_raw.lines().enumerate() {
        let trimmed = raw_line.trim();
        if trimmed.is_empty() {
            continue;
        }
        let (ch_part, name_part) = match trimmed.split_once(' ') {
            Some((c, rest)) => (c.trim(), rest.trim()),
            None => (trimmed, trimmed),
        };
        if ch_part.is_empty() {
            continue;
        }

        let folded_name = fold_spanish_accents(name_part);
        let words: Vec<&str> = folded_name.split_whitespace().collect();
        let first_word = words.first().copied().unwrap_or("");
        let haystack = format!("{ch_part} {folded_name}");

        let mut min_rank = 4u8;
        let mut matched_all = true;
        for &tok in &query_tokens {
            let candidates = std::iter::once(tok)
                .chain(spanish_emoji_synonyms(tok).iter().copied());
            let mut best_for_tok = 0u8;
            for cand in candidates {
                let r = if ch_part == cand || first_word == cand {
                    4
                } else if words.contains(&cand) {
                    3
                } else if first_word.starts_with(cand) {
                    2
                } else if haystack.contains(cand) {
                    1
                } else {
                    0
                };
                if r > best_for_tok {
                    best_for_tok = r;
                }
            }
            if best_for_tok == 0 {
                matched_all = false;
                break;
            }
            min_rank = min_rank.min(best_for_tok);
        }

        if !matched_all {
            continue;
        }

        let cp = ch_part.chars().next().unwrap_or(' ') as u32;
        let is_standard_emoji = line_idx >= 49 && !(0xE000..0xF900).contains(&cp);
        let bonus = if is_standard_emoji { 10u8 } else { 0u8 };
        let recent_bonus = if recent_set.contains(ch_part) { 1u8 } else { 0u8 };

        scored.push((
            min_rank * 4 + bonus + recent_bonus,
            line_idx,
            EmojiItem {
                ch: ch_part.to_string(),
                name: name_part.to_string(),
                codepoint: format_codepoint(ch_part),
                recent: recent_set.contains(ch_part),
            },
        ));
    }

    scored.sort_by(|a, b| b.0.cmp(&a.0).then_with(|| a.1.cmp(&b.1)));
    scored.into_iter().take(cap).map(|(_, _, it)| it).collect()
}

pub fn load_emojis(repo_root: &Path, query: Option<&str>, limit: usize) -> EmojiReport {
    let candidates = [
        repo_root.join("dots/nimbo/emojis.txt"),
        expand_home("~/.config/nimbo/emojis.txt"),
    ];
    let emojis_raw = candidates
        .iter()
        .find_map(|p| fs::read_to_string(p).ok())
        .unwrap_or_default();

    let (_, recent) = load_session_pins_and_emojis(&session_json_path());
    let items = search_emojis_in_text(&emojis_raw, &recent, query, limit);

    EmojiReport {
        query: query.unwrap_or("").trim().to_string(),
        recent,
        items,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    #[test]
    fn test_normalize_js_pin_key_matches_ecmascript_encode_uri_component() {
        assert_eq!(normalize_js_pin_key("   "), "");
        assert_eq!(
            normalize_js_pin_key("hello world | a+b=c"),
            "hello%20world%20%7C%20a%2Bb%3Dc"
        );
        assert_eq!(
            normalize_js_pin_key("keep-_.!~*'()"),
            "keep-_.!~*'()"
        );
        assert_eq!(normalize_js_pin_key("🔥 fuego"), "%F0%9F%94%A5%20fuego");
    }

    #[test]
    fn test_parse_cliphist_lines_classifies_and_skips_cached_thumbnails() {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = std::env::temp_dir().join(format!("nimbo-picker-test-{nanos}"));
        fs::create_dir_all(&dir).unwrap();

        // Pre-poblar miniatura en caché para ID 7756 -> 0 decodificaciones pendientes
        let cached_png = dir.join("7756.png");
        fs::write(&cached_png, b"\x89PNG\r\n\x1a\ncached").unwrap();

        let mut pins = BTreeSet::new();
        pins.insert(normalize_js_pin_key("https://nimbo.dev/docs"));

        let sample = "\
7760\thttps://nimbo.dev/docs
7759\t#F52E3E
7758\tfn main() { println!(\"ok\"); }
7756\t[[ binary data 48 KiB png 473x516 ]]
7755\t[[ binary data 26 KiB webp 800x600 ]]
";

        let (items, pending) = parse_cliphist_lines(sample, 10, &pins, &dir);
        assert_eq!(items.len(), 5);
        assert!(items[0].is_url && items[0].pinned);
        assert!(items[1].is_color);
        assert!(items[2].is_code);
        assert!(items[3].is_image);
        assert_eq!(items[3].thumb_path, cached_png.to_string_lossy());
        assert!(items[4].is_image);
        assert!(items[4].thumb_path.is_empty());

        // Únicamente 7755 queda pendiente; 7756 fue resuelto desde caché en <1ms
        assert_eq!(pending.len(), 1);
        assert_eq!(pending[0].0, 4);

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_search_emojis_supports_spanish_synonyms_and_english_keywords() {
        let sample = "\
← left arrow
🔥 fire af burn flame hot lit
❤️‍🔥 heart on fire burn fire heart love
🚀 rocket launch ship space
";
        let recent = vec!["🔥".to_string()];
        let hits = search_emojis_in_text(sample, &recent, Some("fuego"), 5);
        assert!(!hits.is_empty());
        assert_eq!(hits[0].ch, "🔥");
        assert!(hits[0].recent);
        assert_eq!(hits[0].codepoint, "U+1F525");

        let arrow_hits = search_emojis_in_text(sample, &recent, Some("flecha"), 5);
        assert_eq!(arrow_hits.len(), 1);
        assert_eq!(arrow_hits[0].ch, "←");
    }
}
