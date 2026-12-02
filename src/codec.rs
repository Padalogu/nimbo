use std::collections::BTreeMap;
use std::fmt::Write;

/// Escapa una cadena según RFC 8259 (Sección 7) sin dependencias externas.
/// Escapa `"`, `\`, `\n`, `\r`, `\t`, `\x08` (`\b`), `\x0c` (`\f`) y cualquier
/// carácter de control `< 0x20` como `\u00xx`.
pub fn json_escape(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 8);
    for ch in s.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '\x08' => out.push_str("\\b"),
            '\x0c' => out.push_str("\\f"),
            c if (c as u32) < 0x20 => {
                let _ = write!(out, "\\u{:04x}", c as u32);
            }
            c => out.push(c),
        }
    }
    out
}

/// Elimina comentarios en línea (`# ...`) respetando cadenas entre comillas dobles (`"..."`
/// con escapes `\"` / `\\`) y comillas simples (`'...'`).
pub fn strip_inline_comment(line: &str) -> &str {
    let mut in_double = false;
    let mut in_single = false;
    let mut escaped = false;

    for (idx, ch) in line.char_indices() {
        if in_double {
            if escaped {
                escaped = false;
            } else if ch == '\\' {
                escaped = true;
            } else if ch == '"' {
                in_double = false;
            }
        } else if in_single {
            if ch == '\'' {
                in_single = false;
            }
        } else {
            match ch {
                '"' => in_double = true,
                '\'' => in_single = true,
                '#' => return line[..idx].trim_end(),
                _ => {}
            }
        }
    }

    line
}

/// Divide el interior de un arreglo TOML (`"a, b", "c"`) respetando comas y escapes
/// dentro de comillas dobles o simples. Acepta tanto el interior puro como `[...]`.
pub fn split_quoted_array(inner: &str) -> Vec<String> {
    let trimmed = inner.trim();
    if trimmed.is_empty() {
        return Vec::new();
    }
    let body = trimmed
        .strip_prefix('[')
        .and_then(|s| s.strip_suffix(']'))
        .unwrap_or(trimmed);

    let mut items = Vec::new();
    let mut buf = String::new();
    let mut in_double = false;
    let mut in_single = false;
    let mut escaped = false;
    let mut was_quoted = false;

    for ch in body.chars() {
        if in_double {
            if escaped {
                escaped = false;
                match ch {
                    '"' => buf.push('"'),
                    '\\' => buf.push('\\'),
                    'n' => buf.push('\n'),
                    'r' => buf.push('\r'),
                    't' => buf.push('\t'),
                    'b' => buf.push('\x08'),
                    'f' => buf.push('\x0c'),
                    other => {
                        buf.push('\\');
                        buf.push(other);
                    }
                }
            } else if ch == '\\' {
                escaped = true;
            } else if ch == '"' {
                in_double = false;
            } else {
                buf.push(ch);
            }
        } else if in_single {
            if ch == '\'' {
                in_single = false;
            } else {
                buf.push(ch);
            }
        } else {
            match ch {
                '"' => {
                    if !was_quoted && buf.trim().is_empty() {
                        buf.clear();
                    }
                    in_double = true;
                    was_quoted = true;
                }
                '\'' => {
                    if !was_quoted && buf.trim().is_empty() {
                        buf.clear();
                    }
                    in_single = true;
                    was_quoted = true;
                }
                ',' => {
                    let candidate = if was_quoted {
                        std::mem::take(&mut buf)
                    } else {
                        std::mem::take(&mut buf).trim().to_string()
                    };
                    if was_quoted || !candidate.is_empty() {
                        items.push(candidate);
                    }
                    was_quoted = false;
                }
                _ => {
                    if !was_quoted {
                        buf.push(ch);
                    }
                }
            }
        }
    }

    let candidate = if was_quoted {
        buf
    } else {
        buf.trim().to_string()
    };
    if was_quoted || !candidate.is_empty() {
        items.push(candidate);
    }

    items
}

/// Desenvuelve un escalar de cadena TOML (`"..."` o `'...'`) procesando secuencias de escape.
pub fn unquote_string(raw: &str) -> String {
    let s = raw.trim();
    if let Some(inner) = s.strip_prefix('"').and_then(|v| v.strip_suffix('"')) {
        let mut out = String::with_capacity(inner.len());
        let mut escaped = false;
        for ch in inner.chars() {
            if escaped {
                escaped = false;
                match ch {
                    '"' => out.push('"'),
                    '\\' => out.push('\\'),
                    'n' => out.push('\n'),
                    'r' => out.push('\r'),
                    't' => out.push('\t'),
                    'b' => out.push('\x08'),
                    'f' => out.push('\x0c'),
                    other => {
                        out.push('\\');
                        out.push(other);
                    }
                }
            } else if ch == '\\' {
                escaped = true;
            } else {
                out.push(ch);
            }
        }
        return out;
    }
    if let Some(inner) = s.strip_prefix('\'').and_then(|v| v.strip_suffix('\'')) {
        return inner.to_string();
    }
    s.to_string()
}

/// Árbol JSON mínimo conforme a RFC 8259 (0 crates externos).
#[derive(Debug, Clone, PartialEq)]
pub enum JsonValue {
    Null,
    Bool(bool),
    Number(f64),
    Str(String),
    Array(Vec<JsonValue>),
    Object(BTreeMap<String, JsonValue>),
}

impl JsonValue {
    pub fn as_str(&self) -> Option<&str> {
        match self {
            Self::Str(s) => Some(s.as_str()),
            _ => None,
        }
    }

    pub fn as_bool(&self) -> Option<bool> {
        match self {
            Self::Bool(b) => Some(*b),
            _ => None,
        }
    }

    pub fn as_f64(&self) -> Option<f64> {
        match self {
            Self::Number(n) => Some(*n),
            _ => None,
        }
    }

    pub fn as_array(&self) -> Option<&[JsonValue]> {
        match self {
            Self::Array(a) => Some(a.as_slice()),
            _ => None,
        }
    }

    pub fn as_object(&self) -> Option<&BTreeMap<String, JsonValue>> {
        match self {
            Self::Object(o) => Some(o),
            _ => None,
        }
    }

    pub fn get(&self, key: &str) -> Option<&JsonValue> {
        self.as_object()?.get(key)
    }

    /// Formatea un valor escalar como texto plano para inspección (`--explain`).
    pub fn display_scalar(&self) -> String {
        match self {
            Self::Null => "null".to_string(),
            Self::Bool(b) => b.to_string(),
            Self::Number(n) => {
                if n.fract() == 0.0 && *n >= (i64::MIN as f64) && *n <= (i64::MAX as f64) {
                    format!("{}", *n as i64)
                } else {
                    format!("{n}")
                }
            }
            Self::Str(s) => s.clone(),
            Self::Array(_) | Self::Object(_) => self.to_json_string(),
        }
    }

    pub fn to_json_string(&self) -> String {
        match self {
            Self::Null => "null".to_string(),
            Self::Bool(b) => b.to_string(),
            Self::Number(n) => {
                if !n.is_finite() {
                    "null".to_string()
                } else if n.fract() == 0.0 && *n >= (i64::MIN as f64) && *n <= (i64::MAX as f64) {
                    format!("{}", *n as i64)
                } else {
                    format!("{n}")
                }
            }
            Self::Str(s) => format!("\"{}\"", json_escape(s)),
            Self::Array(items) => {
                let inner = items
                    .iter()
                    .map(Self::to_json_string)
                    .collect::<Vec<_>>()
                    .join(",");
                format!("[{inner}]")
            }
            Self::Object(map) => {
                let inner = map
                    .iter()
                    .map(|(k, v)| format!("\"{}\":{}", json_escape(k), v.to_json_string()))
                    .collect::<Vec<_>>()
                    .join(",");
                format!("{{{inner}}}")
            }
        }
    }
}

pub fn parse_json(input: &str) -> Result<JsonValue, String> {
    let mut parser = JsonParser {
        src: input,
        bytes: input.as_bytes(),
        pos: 0,
    };
    parser.skip_ws();
    let val = parser.parse_value(0)?;
    parser.skip_ws();
    if parser.pos != parser.bytes.len() {
        return Err(format!("Bytes sobrantes en JSON en offset {}", parser.pos));
    }
    Ok(val)
}

struct JsonParser<'a> {
    src: &'a str,
    bytes: &'a [u8],
    pos: usize,
}

impl<'a> JsonParser<'a> {
    fn skip_ws(&mut self) {
        while self.pos < self.bytes.len() {
            match self.bytes[self.pos] {
                b' ' | b'\t' | b'\n' | b'\r' => self.pos += 1,
                _ => break,
            }
        }
    }

    fn peek(&self) -> Option<u8> {
        self.bytes.get(self.pos).copied()
    }

    fn parse_value(&mut self, depth: usize) -> Result<JsonValue, String> {
        if depth > 64 {
            return Err("Profundidad máxima JSON excedida".to_string());
        }
        self.skip_ws();
        let Some(b) = self.peek() else {
            return Err("Fin de entrada inesperado en JSON".to_string());
        };
        match b {
            b'"' => self.parse_string().map(JsonValue::Str),
            b'{' => self.parse_object(depth + 1),
            b'[' => self.parse_array(depth + 1),
            b't' => {
                if self.bytes[self.pos..].starts_with(b"true") {
                    self.pos += 4;
                    Ok(JsonValue::Bool(true))
                } else {
                    Err(format!("Literal inválido en offset {}", self.pos))
                }
            }
            b'f' => {
                if self.bytes[self.pos..].starts_with(b"false") {
                    self.pos += 5;
                    Ok(JsonValue::Bool(false))
                } else {
                    Err(format!("Literal inválido en offset {}", self.pos))
                }
            }
            b'n' => {
                if self.bytes[self.pos..].starts_with(b"null") {
                    self.pos += 4;
                    Ok(JsonValue::Null)
                } else {
                    Err(format!("Literal inválido en offset {}", self.pos))
                }
            }
            b'-' | b'0'..=b'9' => self.parse_number(),
            other => Err(format!(
                "Carácter JSON inesperado '{}' en offset {}",
                other as char, self.pos
            )),
        }
    }

    fn parse_string(&mut self) -> Result<String, String> {
        if self.peek() != Some(b'"') {
            return Err(format!("Se esperaba '\"' en offset {}", self.pos));
        }
        self.pos += 1;
        let mut out = String::new();
        while self.pos < self.bytes.len() {
            let b = self.bytes[self.pos];
            if b == b'"' {
                self.pos += 1;
                return Ok(out);
            }
            if b == b'\\' {
                self.pos += 1;
                let Some(esc) = self.peek() else {
                    return Err("Escape JSON truncado".to_string());
                };
                self.pos += 1;
                match esc {
                    b'"' => out.push('"'),
                    b'\\' => out.push('\\'),
                    b'/' => out.push('/'),
                    b'b' => out.push('\x08'),
                    b'f' => out.push('\x0c'),
                    b'n' => out.push('\n'),
                    b'r' => out.push('\r'),
                    b't' => out.push('\t'),
                    b'u' => {
                        let code = self.parse_hex4()?;
                        if (0xD800..=0xDBFF).contains(&code) {
                            if self.bytes[self.pos..].starts_with(b"\\u") {
                                self.pos += 2;
                                let low = self.parse_hex4()?;
                                if (0xDC00..=0xDFFF).contains(&low) {
                                    let combined = 0x10000
                                        + (((code as u32 - 0xD800) << 10) | (low as u32 - 0xDC00));
                                    if let Some(ch) = char::from_u32(combined) {
                                        out.push(ch);
                                        continue;
                                    }
                                }
                            }
                            out.push('\u{FFFD}');
                        } else if let Some(ch) = char::from_u32(code as u32) {
                            out.push(ch);
                        } else {
                            out.push('\u{FFFD}');
                        }
                    }
                    other => {
                        return Err(format!("Escape JSON inválido '\\{}'", other as char));
                    }
                }
            } else {
                let rest = &self.src[self.pos..];
                let Some(ch) = rest.chars().next() else {
                    return Err("UTF-8 inválido en cadena JSON".to_string());
                };
                out.push(ch);
                self.pos += ch.len_utf8();
            }
        }
        Err("Cadena JSON sin cerrar".to_string())
    }

    fn parse_hex4(&mut self) -> Result<u16, String> {
        if self.pos + 4 > self.bytes.len() {
            return Err("Secuencia \\uXXXX incompleta".to_string());
        }
        let hex_str = &self.src[self.pos..self.pos + 4];
        self.pos += 4;
        u16::from_str_radix(hex_str, 16)
            .map_err(|_| format!("Hexadecimal \\u{hex_str} inválido en JSON"))
    }

    fn parse_number(&mut self) -> Result<JsonValue, String> {
        let start = self.pos;
        if self.peek() == Some(b'-') {
            self.pos += 1;
        }
        while let Some(b'0'..=b'9') = self.peek() {
            self.pos += 1;
        }
        if self.peek() == Some(b'.') {
            self.pos += 1;
            while let Some(b'0'..=b'9') = self.peek() {
                self.pos += 1;
            }
        }
        if matches!(self.peek(), Some(b'e' | b'E')) {
            self.pos += 1;
            if matches!(self.peek(), Some(b'+' | b'-')) {
                self.pos += 1;
            }
            while let Some(b'0'..=b'9') = self.peek() {
                self.pos += 1;
            }
        }
        let slice = &self.src[start..self.pos];
        let num = slice
            .parse::<f64>()
            .map_err(|_| format!("Número JSON inválido: '{slice}'"))?;
        Ok(JsonValue::Number(num))
    }

    fn parse_array(&mut self, depth: usize) -> Result<JsonValue, String> {
        self.pos += 1; // '['
        self.skip_ws();
        let mut items = Vec::new();
        if self.peek() == Some(b']') {
            self.pos += 1;
            return Ok(JsonValue::Array(items));
        }
        loop {
            items.push(self.parse_value(depth)?);
            self.skip_ws();
            match self.peek() {
                Some(b',') => {
                    self.pos += 1;
                }
                Some(b']') => {
                    self.pos += 1;
                    return Ok(JsonValue::Array(items));
                }
                _ => return Err(format!("Se esperaba ',' o ']' en offset {}", self.pos)),
            }
        }
    }

    fn parse_object(&mut self, depth: usize) -> Result<JsonValue, String> {
        self.pos += 1; // '{'
        self.skip_ws();
        let mut map = BTreeMap::new();
        if self.peek() == Some(b'}') {
            self.pos += 1;
            return Ok(JsonValue::Object(map));
        }
        loop {
            self.skip_ws();
            let key = self.parse_string()?;
            self.skip_ws();
            if self.peek() != Some(b':') {
                return Err(format!("Se esperaba ':' en offset {}", self.pos));
            }
            self.pos += 1;
            let val = self.parse_value(depth)?;
            map.insert(key, val);
            self.skip_ws();
            match self.peek() {
                Some(b',') => {
                    self.pos += 1;
                }
                Some(b'}') => {
                    self.pos += 1;
                    return Ok(JsonValue::Object(map));
                }
                _ => return Err(format!("Se esperaba ',' o '}}' en offset {}", self.pos)),
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_json_escape_rfc8259() {
        assert_eq!(json_escape(""), "");
        assert_eq!(json_escape("#F52E3E"), "#F52E3E");
        assert_eq!(
            json_escape("quote \" backslash \\ newline \n cr \r tab \t"),
            "quote \\\" backslash \\\\ newline \\n cr \\r tab \\t"
        );
        assert_eq!(
            json_escape("bs \x08 ff \x0c nul \x00 us \x1f esc \x1b"),
            "bs \\b ff \\f nul \\u0000 us \\u001f esc \\u001b"
        );
        assert_eq!(
            json_escape("Tinta Carmesí °C 🚀"),
            "Tinta Carmesí °C 🚀"
        );
    }

    #[test]
    fn test_strip_inline_comment_preserves_hex_and_escaped_quotes() {
        assert_eq!(strip_inline_comment(""), "");
        assert_eq!(strip_inline_comment("   # pure comment"), "");
        assert_eq!(
            strip_inline_comment(r##"accent = "#F52E3E" # Tinta Carmesí"##),
            r##"accent = "#F52E3E""##
        );
        assert_eq!(
            strip_inline_comment(r##"desc = "quote \"#F52E3E\" inside" # trailing comment"##),
            r##"desc = "quote \"#F52E3E\" inside""##
        );
        assert_eq!(
            strip_inline_comment("literal = '#F52E3E # keep' # strip"),
            "literal = '#F52E3E # keep'"
        );
        assert_eq!(
            strip_inline_comment("target_idle_watts_max = 8.0"),
            "target_idle_watts_max = 8.0"
        );
    }

    #[test]
    fn test_split_quoted_array_handles_commas_escapes_and_empty() {
        assert!(split_quoted_array("").is_empty());
        assert!(split_quoted_array("   ").is_empty());
        assert!(split_quoted_array("[]").is_empty());
        assert!(split_quoted_array("[   ]").is_empty());

        let parsed = split_quoted_array(
            r##""#F52E3E", "Guadalajara, Jalisco", "a\"b\nc\td", 'raw,literal',"##,
        );
        assert_eq!(
            parsed,
            vec![
                "#F52E3E",
                "Guadalajara, Jalisco",
                "a\"b\nc\td",
                "raw,literal"
            ]
        );

        let bracketed = split_quoted_array(r##"["hyprland", "pkg,with,comma", "#F52E3E"]"##);
        assert_eq!(bracketed, vec!["hyprland", "pkg,with,comma", "#F52E3E"]);
    }

    #[test]
    fn test_parse_json_objects_arrays_and_unicode_escapes() {
        let raw = r##"{
            "isDark": true,
            "accentHex": "#F52E3E",
            "count": 48,
            "tags": ["Anime", "Pixel art", "a\"b"],
            "nested": {"nullVal": null, "unicode": "\u00e9"}
        }"##;
        let val = parse_json(raw).expect("valid json");
        assert_eq!(val.get("isDark").and_then(JsonValue::as_bool), Some(true));
        assert_eq!(
            val.get("accentHex").and_then(JsonValue::as_str),
            Some("#F52E3E")
        );
        assert_eq!(val.get("count").and_then(JsonValue::as_f64), Some(48.0));
        let tags = val.get("tags").and_then(JsonValue::as_array).unwrap();
        assert_eq!(tags.len(), 3);
        assert_eq!(tags[2].as_str(), Some("a\"b"));
        assert_eq!(
            val.get("nested")
                .and_then(|n| n.get("unicode"))
                .and_then(JsonValue::as_str),
            Some("é")
        );
    }
}
