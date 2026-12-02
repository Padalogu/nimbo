use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use crate::codec::{split_quoted_array, strip_inline_comment, unquote_string};

#[derive(Debug, Clone, PartialEq)]
pub struct SystemMeta {
    pub project: String,
    pub version: String,
    pub target_idle_watts_max: f64,
    pub target_idle_cpu_percent_max: f64,
}

impl Default for SystemMeta {
    fn default() -> Self {
        Self {
            project: "nimbo".to_string(),
            version: "0.1.0".to_string(),
            target_idle_watts_max: 8.0,
            target_idle_cpu_percent_max: 2.0,
        }
    }
}

#[derive(Debug, Clone, Default)]
pub struct Manifest {
    pub system: SystemMeta,
    pub modules: BTreeMap<String, ModuleSpec>,
    pub links: Vec<LinkSpec>,
}

#[derive(Debug, Clone, Default)]
pub struct ModuleSpec {
    pub optional: bool,
    pub description: String,
    pub arch: Vec<String>,
    pub aur: Vec<String>,
    pub fedora: Vec<String>,
    pub copr: Vec<String>,
    pub nix: Vec<String>,
}

#[derive(Debug, Clone, Default)]
pub struct LinkSpec {
    pub module: String,
    pub source: String,
    pub target: String,
}

pub fn load_manifest(path: &Path) -> Result<Manifest, String> {
    let raw = fs::read_to_string(path)
        .map_err(|e| format!("No se pudo leer el manifiesto {}: {e}", path.display()))?;
    parse_manifest(&raw)
}

pub fn parse_manifest(raw: &str) -> Result<Manifest, String> {
    let mut manifest = Manifest::default();

    #[derive(PartialEq)]
    enum Section {
        None,
        Meta,
        Module(String),
        Link,
    }

    let mut current = Section::None;
    let mut active_array_key: Option<String> = None;
    let mut active_array_buf = String::new();

    for raw_line in raw.lines() {
        let line = strip_inline_comment(raw_line).trim();
        if line.is_empty() {
            continue;
        }

        if let Some(key) = &active_array_key {
            active_array_buf.push(' ');
            active_array_buf.push_str(line);
            if has_balanced_unquoted_array(&active_array_buf) {
                let items = parse_string_array(&active_array_buf);
                if let Section::Module(mod_name) = &current
                    && let Some(m) = manifest.modules.get_mut(mod_name)
                {
                    assign_module_list(m, key, items);
                }
                active_array_key = None;
                active_array_buf.clear();
            }
            continue;
        }

        if line == "[[links]]" {
            manifest.links.push(LinkSpec::default());
            current = Section::Link;
            continue;
        }

        if line.starts_with('[') && line.ends_with(']') && !line.contains('=') {
            let sec = line[1..line.len() - 1].trim();
            if sec == "meta" || sec == "system" {
                current = Section::Meta;
            } else if let Some(mod_name) = sec.strip_prefix("modules.") {
                manifest
                    .modules
                    .entry(mod_name.to_string())
                    .or_default();
                current = Section::Module(mod_name.to_string());
            } else {
                current = Section::None;
            }
            continue;
        }

        if let Some((k, v)) = line.split_once('=') {
            let key = k.trim();
            let val = v.trim();

            match &current {
                Section::Meta => match key {
                    "project" => manifest.system.project = unquote_string(val),
                    "version" => manifest.system.version = unquote_string(val),
                    "target_idle_watts_max" => {
                        if let Ok(w) = val.parse::<f64>() {
                            manifest.system.target_idle_watts_max = w;
                        }
                    }
                    "target_idle_cpu_percent_max" => {
                        if let Ok(c) = val.parse::<f64>() {
                            manifest.system.target_idle_cpu_percent_max = c;
                        }
                    }
                    _ => {}
                },
                Section::Module(mod_name) => {
                    if val.starts_with('[') && !has_balanced_unquoted_array(val) {
                        active_array_key = Some(key.to_string());
                        active_array_buf = val.to_string();
                    } else if val.starts_with('[') {
                        let items = parse_string_array(val);
                        if let Some(m) = manifest.modules.get_mut(mod_name) {
                            assign_module_list(m, key, items);
                        }
                    } else if key == "description"
                        && let Some(m) = manifest.modules.get_mut(mod_name)
                    {
                        m.description = unquote_string(val);
                    } else if key == "optional"
                        && let Some(m) = manifest.modules.get_mut(mod_name)
                    {
                        match val.trim() {
                            "true" => m.optional = true,
                            "false" => m.optional = false,
                            _ => {}
                        }
                    }
                }
                Section::Link => {
                    if let Some(last) = manifest.links.last_mut() {
                        match key {
                            "module" => last.module = unquote_string(val),
                            "source" => last.source = unquote_string(val),
                            "target" => last.target = unquote_string(val),
                            _ => {}
                        }
                    }
                }
                Section::None => {}
            }
        }
    }

    Ok(manifest)
}

fn has_balanced_unquoted_array(s: &str) -> bool {
    let mut depth = 0i32;
    let mut in_double = false;
    let mut in_single = false;
    let mut escaped = false;
    let mut saw_open = false;

    for ch in s.chars() {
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
                '[' => {
                    depth += 1;
                    saw_open = true;
                }
                ']' => {
                    depth -= 1;
                    if saw_open && depth <= 0 {
                        return true;
                    }
                }
                _ => {}
            }
        }
    }
    false
}

fn assign_module_list(module: &mut ModuleSpec, key: &str, items: Vec<String>) {
    match key {
        "arch" => module.arch = items,
        "aur" => module.aur = items,
        "fedora" => module.fedora = items,
        "copr" => module.copr = items,
        "nix" => module.nix = items,
        _ => {}
    }
}

fn parse_string_array(raw: &str) -> Vec<String> {
    split_quoted_array(raw)
        .into_iter()
        .filter(|s| !s.is_empty())
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_default_system_meta() {
        let m = parse_manifest("").expect("empty manifest ok");
        assert_eq!(m.system.target_idle_watts_max, 8.0);
        assert_eq!(m.system.target_idle_cpu_percent_max, 2.0);
    }

    #[test]
    fn test_parse_manifest_with_cpu_target_and_quoted_special_chars() {
        let sample = r#"
[meta]
project = "nimbo"
version = "0.1.0"
target_idle_watts_max = 7.5
target_idle_cpu_percent_max = 0.5 # presupuesto estricto de CPU

[modules.core]
description = "Core Wayland #F52E3E, compositor y portales" # comentario inline
arch = [
    "hyprland",
    "pkg,with,commas",
    "pkg#hash",
]
aur = ["quickshell-git", "awww"] # comentario en arreglo inline

[[links]]
module = "hypr"
source = "dots/hypr"
target = "~/.config/hypr-nimbo" # ruta destino
"#;
        let m = parse_manifest(sample).expect("parse ok");
        assert_eq!(m.system.target_idle_watts_max, 7.5);
        assert_eq!(m.system.target_idle_cpu_percent_max, 0.5);
        assert_eq!(
            m.modules["core"].description,
            "Core Wayland #F52E3E, compositor y portales"
        );
        assert_eq!(
            m.modules["core"].arch,
            vec!["hyprland", "pkg,with,commas", "pkg#hash"]
        );
        assert_eq!(m.modules["core"].aur, vec!["quickshell-git", "awww"]);
        assert_eq!(m.links.len(), 1);
        assert_eq!(m.links[0].module, "hypr");
        assert_eq!(m.links[0].target, "~/.config/hypr-nimbo");
    }

    #[test]
    fn test_parse_manifest_optional_module() {
        let sample = r#"
[modules.core]
description = "Obligatorio"
arch = ["hyprland"]

[modules.optional_cli]
optional = true
description = "Opcionales"
arch = ["btop"]
fedora = ["btop"]
nix = ["btop"]

[modules.explicit_false]
optional = false
description = "Explícitamente obligatorio"
arch = ["kitty"]
"#;
        let m = parse_manifest(sample).expect("parse ok");
        assert!(!m.modules["core"].optional);
        assert!(m.modules["optional_cli"].optional);
        assert_eq!(m.modules["optional_cli"].arch, vec!["btop"]);
        assert_eq!(m.modules["optional_cli"].fedora, vec!["btop"]);
        assert_eq!(m.modules["optional_cli"].nix, vec!["btop"]);
        assert!(!m.modules["explicit_false"].optional);
    }
}
