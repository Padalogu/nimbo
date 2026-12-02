use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::thread;
use std::time::{Duration, UNIX_EPOCH};

use crate::codec::{JsonValue, json_escape, parse_json};
use crate::linker::expand_home;
use crate::system::which_exists;
use crate::theme;

const STATIC_DEFAULT_ACCENT: &str = "#F52E3E";

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum WallpaperBackend {
    WallpaperEngine,
    StaticImage,
}

impl WallpaperBackend {
    pub fn as_str(&self) -> &str {
        match self {
            Self::WallpaperEngine => "waywallen",
            Self::StaticImage => "static",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SurfaceRamp {
    pub base: String,
    pub bar: String,
    pub card: String,
    pub elevated: String,
    pub muted: String,
    pub border: String,
    pub accent_soft: String,
}

impl SurfaceRamp {
    fn from_slice(hexes: &[&str; 7]) -> Self {
        Self {
            base: hexes[0].to_string(),
            bar: hexes[1].to_string(),
            card: hexes[2].to_string(),
            elevated: hexes[3].to_string(),
            muted: hexes[4].to_string(),
            border: hexes[5].to_string(),
            accent_soft: hexes[6].to_string(),
        }
    }

    pub fn to_json(&self) -> String {
        format!(
            "{{\"base\":\"{}\",\"bar\":\"{}\",\"card\":\"{}\",\"elevated\":\"{}\",\"muted\":\"{}\",\"border\":\"{}\",\"accentSoft\":\"{}\"}}",
            json_escape(&self.base),
            json_escape(&self.bar),
            json_escape(&self.card),
            json_escape(&self.elevated),
            json_escape(&self.muted),
            json_escape(&self.border),
            json_escape(&self.accent_soft),
        )
    }

    fn from_json_value(val: &JsonValue) -> Option<Self> {
        Some(Self {
            base: val.get("base")?.as_str()?.to_string(),
            bar: val.get("bar")?.as_str()?.to_string(),
            card: val.get("card")?.as_str()?.to_string(),
            elevated: val.get("elevated")?.as_str()?.to_string(),
            muted: val.get("muted")?.as_str()?.to_string(),
            border: val.get("border")?.as_str()?.to_string(),
            accent_soft: val.get("accentSoft")?.as_str()?.to_string(),
        })
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct WallpaperPalette {
    pub is_dark: bool,
    pub primary_hex: String,
    pub accent_hex: String,
    pub dark: SurfaceRamp,
    pub light: SurfaceRamp,
}

impl Default for WallpaperPalette {
    fn default() -> Self {
        Self {
            is_dark: true,
            primary_hex: "#1F1C19".to_string(),
            accent_hex: "#DBA453".to_string(),
            dark: SurfaceRamp {
                base: "#1F1C19".to_string(),
                bar: "#1A1714".to_string(),
                card: "#2A2621".to_string(),
                elevated: "#35302A".to_string(),
                muted: "#3E3831".to_string(),
                border: "#483F2D".to_string(),
                accent_soft: "#4A3F29".to_string(),
            },
            light: SurfaceRamp {
                base: "#F6F3EB".to_string(),
                bar: "#F1EDE3".to_string(),
                card: "#EBE6DA".to_string(),
                elevated: "#E3DDD0".to_string(),
                muted: "#DED7C9".to_string(),
                border: "#E9DEC6".to_string(),
                accent_soft: "#F3E8D0".to_string(),
            },
        }
    }
}

impl WallpaperPalette {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"isDark\":{},\"primaryHex\":\"{}\",\"accentHex\":\"{}\",\"dark\":{},\"light\":{}}}",
            self.is_dark,
            json_escape(&self.primary_hex),
            json_escape(&self.accent_hex),
            self.dark.to_json(),
            self.light.to_json(),
        )
    }

    pub fn from_json_value(val: &JsonValue) -> Option<Self> {
        Some(Self {
            is_dark: val.get("isDark")?.as_bool()?,
            primary_hex: val.get("primaryHex")?.as_str()?.to_string(),
            accent_hex: val.get("accentHex")?.as_str()?.to_string(),
            dark: SurfaceRamp::from_json_value(val.get("dark")?)?,
            light: SurfaceRamp::from_json_value(val.get("light")?)?,
        })
    }

    /// Genera la tabla Lua estilo Catppuccin para Neovim (`$XDG_STATE_HOME/nimbo/matugen_colors.lua`).
    pub fn to_nvim_lua(&self) -> String {
        let acc = self.accent_hex.to_ascii_lowercase();
        let d_bar = self.dark.bar.to_ascii_lowercase();
        let d_base = self.dark.base.to_ascii_lowercase();
        let d_card = self.dark.card.to_ascii_lowercase();
        let d_elev = self.dark.elevated.to_ascii_lowercase();
        let d_mute = self.dark.muted.to_ascii_lowercase();
        let d_bord = self.dark.border.to_ascii_lowercase();

        format!(
            "return {{\n\
             \x20 -- Core Backgrounds (Deepest Darks)\n\
             \x20 crust     = \"{d_bar}\",\n\
             \x20 mantle    = \"{d_bar}\",\n\
             \x20 base      = \"{d_base}\",\n\n\
             \x20 -- UI Elements & Overlays\n\
             \x20 surface0  = \"{d_card}\",\n\
             \x20 surface1  = \"{d_elev}\",\n\
             \x20 surface2  = \"{d_mute}\",\n\
             \x20 overlay0  = \"{d_bord}\",\n\
             \x20 overlay1  = \"#8e9099\",\n\
             \x20 overlay2  = \"#c4c6d0\",\n\n\
             \x20 -- Text & Foreground (Brightest Light)\n\
             \x20 subtext0  = \"#c4c6d0\",\n\
             \x20 subtext1  = \"#e2e2e9\",\n\
             \x20 text      = \"#e2e2e9\",\n\n\
             \x20 -- Syntax Highlights (Bright Accents ONLY)\n\
             \x20 rosewater = \"{acc}\",\n\
             \x20 flamingo  = \"#debcdf\",\n\
             \x20 pink      = \"#debcdf\",\n\
             \x20 mauve     = \"#debcdf\",\n\
             \x20 red       = \"#ffb4ab\",\n\
             \x20 maroon    = \"#ffb4ab\",\n\
             \x20 peach     = \"#bfc6dc\",\n\
             \x20 yellow    = \"#bfc6dc\",\n\
             \x20 green     = \"{acc}\",\n\
             \x20 teal      = \"#bfc6dc\",\n\
             \x20 sky       = \"{acc}\",\n\
             \x20 sapphire  = \"#bfc6dc\",\n\
             \x20 blue      = \"{acc}\",\n\
             \x20 lavender  = \"#debcdf\",\n\
             }}\n"
        )
    }

    fn active_ramp(&self) -> (&SurfaceRamp, &str, &str, &str) {
        if self.is_dark {
            (&self.dark, "#E6EDF5", "#8E96A4", "#0C1014")
        } else {
            (&self.light, "#141A22", "#556070", "#FFFFFF")
        }
    }

    /// Genera el archivo de colores dinámico para Kitty (`$XDG_STATE_HOME/nimbo/kitty-colors.conf`).
    pub fn to_kitty_conf(&self) -> String {
        let (ramp, fg, fg_muted, on_acc) = self.active_ramp();
        let acc = self.accent_hex.as_str();
        let red = if self.is_dark { "#FFB4AB" } else { "#BA1A1A" };
        let green = if self.is_dark { "#8BE3B5" } else { "#146C43" };
        let yellow = if self.is_dark { "#F6CA7A" } else { "#8A5A00" };
        let magenta = if self.is_dark { "#DEBCDF" } else { "#6E4A75" };
        let cyan = if self.is_dark { "#8CD4E8" } else { "#00667A" };

        format!(
            "# Nimbo Dynamic Kitty Colors — generated by nimbo\n\
             foreground {fg}\n\
             background {}\n\
             selection_foreground {on_acc}\n\
             selection_background {acc}\n\
             cursor {acc}\n\
             cursor_text_color {on_acc}\n\
             url_color {acc}\n\n\
             active_tab_foreground {on_acc}\n\
             active_tab_background {acc}\n\
             inactive_tab_foreground {fg_muted}\n\
             inactive_tab_background {}\n\
             tab_bar_background {}\n\n\
             active_border_color {acc}\n\
             inactive_border_color {}\n\
             bell_border_color {red}\n\n\
             color0 {}\n\
             color8 {}\n\
             color1 {red}\n\
             color9 {red}\n\
             color2 {green}\n\
             color10 {green}\n\
             color3 {yellow}\n\
             color11 {yellow}\n\
             color4 {acc}\n\
             color12 {acc}\n\
             color5 {magenta}\n\
             color13 {magenta}\n\
             color6 {cyan}\n\
             color14 {cyan}\n\
             color7 {fg_muted}\n\
             color15 {fg}\n",
            ramp.base, ramp.card, ramp.bar, ramp.border, ramp.bar, ramp.muted
        )
    }

    /// Genera el tema dinámico para btop (`$XDG_STATE_HOME/nimbo/btop-nimbo.theme`).
    pub fn to_btop_theme(&self) -> String {
        let (ramp, fg, fg_muted, _) = self.active_ramp();
        let acc = self.accent_hex.as_str();
        let warn = if self.is_dark { "#FFB4AB" } else { "#BA1A1A" };
        let mid = if self.is_dark { "#9CC8FF" } else { "#3C6E9E" };
        let hi = if self.is_dark { "#8BE3B5" } else { "#146C43" };

        format!(
            "# Nimbo Dynamic btop Theme — generated by nimbo\n\
             theme[main_bg]=\"{}\"\n\
             theme[main_fg]=\"{fg}\"\n\
             theme[title]=\"{fg}\"\n\
             theme[hi_fg]=\"{acc}\"\n\
             theme[selected_bg]=\"{}\"\n\
             theme[selected_fg]=\"{fg}\"\n\
             theme[inactive_fg]=\"{fg_muted}\"\n\
             theme[graph_text]=\"{fg_muted}\"\n\
             theme[meter_bg]=\"{}\"\n\
             theme[proc_misc]=\"{mid}\"\n\
             theme[cpu_box]=\"{}\"\n\
             theme[mem_box]=\"{}\"\n\
             theme[net_box]=\"{}\"\n\
             theme[proc_box]=\"{}\"\n\
             theme[div_line]=\"{}\"\n\
             theme[temp_start]=\"{hi}\"\n\
             theme[temp_mid]=\"{mid}\"\n\
             theme[temp_end]=\"{warn}\"\n\
             theme[cpu_start]=\"{acc}\"\n\
             theme[cpu_mid]=\"{mid}\"\n\
             theme[cpu_end]=\"{hi}\"\n\
             theme[free_start]=\"{hi}\"\n\
             theme[free_mid]=\"{mid}\"\n\
             theme[free_end]=\"{acc}\"\n\
             theme[cached_start]=\"{mid}\"\n\
             theme[cached_mid]=\"{acc}\"\n\
             theme[cached_end]=\"{hi}\"\n\
             theme[available_start]=\"{acc}\"\n\
             theme[available_mid]=\"{mid}\"\n\
             theme[available_end]=\"{hi}\"\n\
             theme[used_start]=\"{mid}\"\n\
             theme[used_mid]=\"{acc}\"\n\
             theme[used_end]=\"{warn}\"\n\
             theme[download_start]=\"{acc}\"\n\
             theme[download_mid]=\"{mid}\"\n\
             theme[download_end]=\"{hi}\"\n\
             theme[upload_start]=\"{hi}\"\n\
             theme[upload_mid]=\"{mid}\"\n\
             theme[upload_end]=\"{acc}\"\n\
             theme[process_start]=\"{acc}\"\n\
             theme[process_mid]=\"{mid}\"\n\
             theme[process_end]=\"{hi}\"\n",
            ramp.base,
            ramp.accent_soft,
            ramp.elevated,
            ramp.border,
            ramp.border,
            ramp.border,
            ramp.border,
            ramp.border
        )
    }

    /// Genera la hoja CSS dinámica para Vesktop / Vencord (`vesktop-nimbo.theme.css`).
    pub fn to_vesktop_css(&self) -> String {
        let (ramp, fg, fg_muted, on_acc) = self.active_ramp();
        let acc = self.accent_hex.as_str();
        format!(
            "/**\n * @name Nimbo Dynamic Theme\n * @description Paleta dinámica Nimbo\n * @version 1.0.0\n * @author Nimbo\n */\n\
             :root,\n.theme-dark,\n.theme-light {{\n\
             \x20 --nimbo-bg-0: {};\n\
             \x20 --nimbo-bg-1: {};\n\
             \x20 --nimbo-bg-2: {};\n\
             \x20 --nimbo-bg-3: {};\n\
             \x20 --nimbo-bg-4: {};\n\
             \x20 --nimbo-fg: {fg};\n\
             \x20 --nimbo-fg-muted: {fg_muted};\n\
             \x20 --nimbo-accent: {acc};\n\
             \x20 --nimbo-on-accent: {on_acc};\n\
             \x20 --nimbo-accent-soft: {};\n\
             \x20 --nimbo-border: {};\n\
             \x20 --background-primary: var(--nimbo-bg-1) !important;\n\
             \x20 --background-secondary: var(--nimbo-bg-2) !important;\n\
             \x20 --background-secondary-alt: var(--nimbo-bg-0) !important;\n\
             \x20 --background-tertiary: var(--nimbo-bg-0) !important;\n\
             \x20 --background-accent: var(--nimbo-bg-4) !important;\n\
             \x20 --background-floating: var(--nimbo-bg-3) !important;\n\
             \x20 --bg-base-primary: var(--nimbo-bg-1) !important;\n\
             \x20 --bg-base-secondary: var(--nimbo-bg-2) !important;\n\
             \x20 --bg-base-tertiary: var(--nimbo-bg-0) !important;\n\
             \x20 --bg-surface-raised: var(--nimbo-bg-3) !important;\n\
             \x20 --bg-surface-overlay: var(--nimbo-bg-4) !important;\n\
             \x20 --channeltextarea-background: var(--nimbo-bg-3) !important;\n\
             \x20 --text-normal: var(--nimbo-fg) !important;\n\
             \x20 --text-muted: var(--nimbo-fg-muted) !important;\n\
             \x20 --header-primary: var(--nimbo-fg) !important;\n\
             \x20 --header-secondary: var(--nimbo-fg-muted) !important;\n\
             \x20 --brand-experiment: var(--nimbo-accent) !important;\n\
             \x20 --brand-500: var(--nimbo-accent) !important;\n\
             \x20 --button-filled-brand-background: var(--nimbo-accent) !important;\n\
             \x20 --button-filled-brand-text: var(--nimbo-on-accent) !important;\n\
             \x20 --interactive-active: var(--nimbo-fg) !important;\n\
             \x20 --interactive-hover: var(--nimbo-fg) !important;\n\
             \x20 --interactive-normal: var(--nimbo-fg-muted) !important;\n\
             }}\n",
            ramp.bar, ramp.base, ramp.card, ramp.elevated, ramp.muted, ramp.accent_soft, ramp.border
        )
    }

    /// Genera `spicetify-nimbo.ini` en formato hex sin `#` para Spicetify.
    pub fn to_spicetify_ini(&self) -> String {
        let strip = |h: &str| h.trim().trim_start_matches('#').to_ascii_uppercase();
        let (ramp, fg, fg_muted, _) = self.active_ramp();
        let acc = strip(&self.accent_hex);
        let err = if self.is_dark { "FFB4AB" } else { "BA1A1A" };
        format!(
            "[nimbo]\n\
             text               = {}\n\
             subtext            = {}\n\
             main               = {}\n\
             main-elevated      = {}\n\
             highlight          = {}\n\
             highlight-elevated = {}\n\
             sidebar            = {}\n\
             player             = {}\n\
             card               = {}\n\
             shadow             = {}\n\
             selected-row       = {}\n\
             button             = {acc}\n\
             button-active      = {acc}\n\
             button-disabled    = {}\n\
             tab-active         = {}\n\
             notification       = {acc}\n\
             notification-error = {err}\n\
             misc               = {acc}\n",
            strip(fg),
            strip(fg_muted),
            strip(&ramp.base),
            strip(&ramp.card),
            strip(&ramp.elevated),
            strip(&ramp.muted),
            strip(&ramp.bar),
            strip(&ramp.bar),
            strip(&ramp.card),
            strip(&ramp.bar),
            strip(fg),
            strip(&ramp.border),
            strip(&ramp.accent_soft),
        )
    }

    /// Genera variables CSS GTK 3/4 (`$XDG_STATE_HOME/nimbo/gtk-colors.css`).
    pub fn to_gtk_css(&self, is_dark: bool) -> String {
        let (ramp, fg) = if is_dark {
            (&self.dark, "#E6EDF5")
        } else {
            (&self.light, "#141A22")
        };
        let acc = self.accent_hex.as_str();
        let on_acc = match parse_hex_rgb(acc) {
            Some((r, g, b)) => {
                let luma = 0.2126 * f64::from(r) + 0.7152 * f64::from(g) + 0.0722 * f64::from(b);
                if luma > 140.0 { "#0C1014" } else { "#FFFFFF" }
            }
            None => if is_dark { "#0C1014" } else { "#FFFFFF" },
        };
        format!(
            "/* Nimbo Dynamic GTK Palette — generated into ~/.local/state/nimbo/gtk-colors.css */\n\
             @define-color accent_color {acc};\n\
             @define-color accent_bg_color {acc};\n\
             @define-color accent_fg_color {on_acc};\n\
             @define-color window_bg_color {};\n\
             @define-color window_fg_color {fg};\n\
             @define-color view_bg_color {};\n\
             @define-color view_fg_color {fg};\n\
             @define-color headerbar_bg_color {};\n\
             @define-color headerbar_fg_color {fg};\n\
             @define-color headerbar_border_color {};\n\
             @define-color card_bg_color {};\n\
             @define-color card_fg_color {fg};\n\
             @define-color popover_bg_color {};\n\
             @define-color popover_fg_color {fg};\n\
             @define-color dialog_bg_color {};\n\
             @define-color dialog_fg_color {fg};\n\
             @define-color sidebar_bg_color {};\n\
             @define-color sidebar_fg_color {fg};\n\
             @define-color sidebar_border_color {};\n\
             @define-color theme_bg_color @window_bg_color;\n\
             @define-color theme_fg_color @window_fg_color;\n\
             @define-color theme_base_color @view_bg_color;\n\
             @define-color theme_text_color @view_fg_color;\n\
             @define-color theme_selected_bg_color {acc};\n\
             @define-color theme_selected_fg_color {on_acc};\n\
             @define-color borders {};\n",
            ramp.base,
            ramp.bar,
            ramp.bar,
            ramp.border,
            ramp.card,
            ramp.elevated,
            ramp.card,
            ramp.bar,
            ramp.border,
            ramp.border,
        )
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct CuratedSchemeSpec {
    pub id: &'static str,
    pub label: &'static str,
    pub subtitle: &'static str,
    pub primary: &'static str,
    pub accent: &'static str,
    pub dark: [&'static str; 7],
    pub light: [&'static str; 7],
}

impl CuratedSchemeSpec {
    pub fn to_palette(self, is_dark: bool) -> WallpaperPalette {
        WallpaperPalette {
            is_dark,
            primary_hex: self.primary.to_string(),
            accent_hex: self.accent.to_string(),
            dark: SurfaceRamp::from_slice(&self.dark),
            light: SurfaceRamp::from_slice(&self.light),
        }
    }

    pub fn to_json(self) -> String {
        let pal = self.to_palette(true);
        format!(
            "{{\"id\":\"{}\",\"label\":\"{}\",\"subtitle\":\"{}\",\"primary\":\"{}\",\"accent\":\"{}\",\"dark\":{},\"light\":{}}}",
            json_escape(self.id),
            json_escape(self.label),
            json_escape(self.subtitle),
            json_escape(self.primary),
            json_escape(self.accent),
            pal.dark.to_json(),
            pal.light.to_json(),
        )
    }
}

pub const CURATED_SCHEMES: &[CuratedSchemeSpec] = &[
    CuratedSchemeSpec {
        id: "nimbo-tinta",
        label: "Nimbo Tinta",
        subtitle: "Editorial Bícroma",
        primary: "#181C20",
        accent: "#F52E3E",
        dark: ["#14181B", "#20262A", "#262D32", "#2E363C", "#1B2024", "#363F45", "#3B1D23"],
        light: ["#F6F6F2", "#ECECE6", "#E5E5DE", "#FFFFFF", "#EAEAE3", "#D4D4CA", "#FCE5E7"],
    },
    CuratedSchemeSpec {
        id: "nimbo-oro",
        label: "Nimbo Oro",
        subtitle: "Obsidiana & Ámbar",
        primary: "#2A2318",
        accent: "#DBAE63",
        dark: ["#141210", "#1E1B17", "#26221D", "#302B24", "#191613", "#3D362C", "#3A2F1D"],
        light: ["#FBF8F1", "#F2ECE0", "#EAE2D3", "#FFFFFF", "#EFE8DA", "#D8CEBC", "#F7ECD6"],
    },
    CuratedSchemeSpec {
        id: "catppuccin",
        label: "Catppuccin",
        subtitle: "Mocha / Latte",
        primary: "#313244",
        accent: "#CBA6F7",
        dark: ["#181825", "#1E1E2E", "#26273A", "#313244", "#1B1B2A", "#45475A", "#372D4B"],
        light: ["#EFF1F5", "#E6E9EF", "#DCE0E8", "#FFFFFF", "#E9ECF2", "#BCC0CC", "#EAE0F8"],
    },
    CuratedSchemeSpec {
        id: "tokyonight",
        label: "Tokyo Night",
        subtitle: "Storm / Day",
        primary: "#24283B",
        accent: "#7AA2F7",
        dark: ["#16161E", "#1A1B26", "#24283B", "#2F3549", "#1D202F", "#3B4261", "#222D4A"],
        light: ["#E1E2E7", "#D5D6DB", "#CBCED6", "#F2F3F7", "#DADCE2", "#B4B8C4", "#D6E1FA"],
    },
    CuratedSchemeSpec {
        id: "rose-pine",
        label: "Rosé Pine",
        subtitle: "Main / Dawn",
        primary: "#26233A",
        accent: "#EBBCBA",
        dark: ["#191724", "#1F1D2E", "#26233A", "#312E47", "#1C1A29", "#403D52", "#3C2E37"],
        light: ["#FAF4ED", "#F2E9E1", "#EBE0D6", "#FFFAF3", "#F5EDE5", "#DFDAD9", "#F7E3DF"],
    },
    CuratedSchemeSpec {
        id: "gruvbox",
        label: "Gruvbox",
        subtitle: "Material Dark / Light",
        primary: "#32302F",
        accent: "#D8A657",
        dark: ["#1D2021", "#282828", "#32302F", "#3C3836", "#242424", "#504945", "#423523"],
        light: ["#FBF1C7", "#F2E5BC", "#EBDBB2", "#FFF9DF", "#F5EAC2", "#D5C4A1", "#F3E1B6"],
    },
    CuratedSchemeSpec {
        id: "nord",
        label: "Nord",
        subtitle: "Polar Night / Snow",
        primary: "#3B4252",
        accent: "#88C0D0",
        dark: ["#242933", "#2E3440", "#3B4252", "#434C5E", "#292E39", "#4C566A", "#2B404B"],
        light: ["#ECEFF4", "#E5E9F0", "#D8DEE9", "#F8FAFC", "#E8ECF3", "#C2C9D6", "#D8ECF2"],
    },
    CuratedSchemeSpec {
        id: "dracula",
        label: "Dracula",
        subtitle: "Classic / Alucard",
        primary: "#282A36",
        accent: "#BD93F9",
        dark: ["#1E1F29", "#282A36", "#313442", "#3B3F51", "#232530", "#44475A", "#352B4A"],
        light: ["#F8F8F2", "#EFEFE8", "#E6E6DE", "#FFFFFF", "#F2F2EB", "#CECEC4", "#EBE0FA"],
    },
    CuratedSchemeSpec {
        id: "everforest",
        label: "Everforest",
        subtitle: "Medium Forest",
        primary: "#2D353B",
        accent: "#A7C080",
        dark: ["#232A2E", "#2D353B", "#343F44", "#3D484D", "#283035", "#475258", "#313E2E"],
        light: ["#FDF6E3", "#F4ECD8", "#EFE7D2", "#FFFBEF", "#F8F0DC", "#DDD6C1", "#E5EED4"],
    },
    CuratedSchemeSpec {
        id: "kanagawa",
        label: "Kanagawa",
        subtitle: "Wave / Lotus",
        primary: "#2A2A37",
        accent: "#957FB8",
        dark: ["#16161D", "#1F1F28", "#2A2A37", "#363646", "#1B1B23", "#434357", "#2E283D"],
        light: ["#F2ECBC", "#E7DBA0", "#DFD193", "#F9F4CF", "#ECE2AC", "#C9B97E", "#E4DBF0"],
    },
    CuratedSchemeSpec {
        id: "solarized",
        label: "Solarized",
        subtitle: "Osaka Cyan",
        primary: "#073642",
        accent: "#2AA198",
        dark: ["#00212B", "#002B36", "#073642", "#0D4352", "#032630", "#195463", "#0B3F42"],
        light: ["#FDF6E3", "#EEE8D5", "#E6DFCA", "#FFFBF0", "#F5EEDC", "#D1C9B2", "#D6EFEA"],
    },
];

pub fn list_curated_schemes() -> &'static [CuratedSchemeSpec] {
    CURATED_SCHEMES
}

pub fn find_curated_scheme(scheme_id: &str) -> Option<&'static CuratedSchemeSpec> {
    let norm = scheme_id.trim();
    CURATED_SCHEMES
        .iter()
        .find(|s| s.id.eq_ignore_ascii_case(norm))
}

pub fn palette_for_scheme(scheme_id: &str) -> Option<WallpaperPalette> {
    find_curated_scheme(scheme_id).map(|s| s.to_palette(true))
}

pub fn curated_scheme_label(scheme_id: &str) -> Option<&'static str> {
    find_curated_scheme(scheme_id).map(|s| s.label)
}

#[derive(Debug, Clone)]
pub struct WallpaperEntry {
    pub id: String,
    pub workshop_id: String,
    pub title: String,
    pub kind: String,
    pub backend: WallpaperBackend,
    pub preview_path: PathBuf,
    pub asset_path: PathBuf,
    pub rating: String,
    pub is_explicit: bool,
    pub tags: Vec<String>,
    pub palette: WallpaperPalette,
}

impl WallpaperEntry {
    pub fn to_json(&self) -> String {
        let preview_str = self.preview_path.to_string_lossy();
        let preview_url = if preview_str.is_empty() {
            String::new()
        } else {
            format!("file://{preview_str}")
        };
        let tags_json = self
            .tags
            .iter()
            .map(|t| format!("\"{}\"", json_escape(t)))
            .collect::<Vec<_>>()
            .join(",");

        format!(
            "{{\"id\":\"{}\",\"workshopId\":\"{}\",\"title\":\"{}\",\"kind\":\"{}\",\"backend\":\"{}\",\"preview\":\"{}\",\"previewUrl\":\"{}\",\"asset\":\"{}\",\"rating\":\"{}\",\"isExplicit\":{},\"tags\":[{}],\"palette\":{}}}",
            json_escape(&self.id),
            json_escape(&self.workshop_id),
            json_escape(&self.title),
            json_escape(&self.kind),
            json_escape(self.backend.as_str()),
            json_escape(&preview_str),
            json_escape(&preview_url),
            json_escape(&self.asset_path.to_string_lossy()),
            json_escape(&self.rating),
            self.is_explicit,
            tags_json,
            self.palette.to_json(),
        )
    }
}

#[derive(Debug, Clone)]
pub struct WallpaperCatalog {
    pub current_id: String,
    pub items: Vec<WallpaperEntry>,
}

impl WallpaperCatalog {
    pub fn to_json(&self) -> String {
        let items_json = self
            .items
            .iter()
            .map(WallpaperEntry::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"currentId\":\"{}\",\"items\":[{}]}}",
            json_escape(&self.current_id),
            items_json
        )
    }
}

const DBUS_DEST: &str = "org.waywallen.waywallen.Daemon";
const DBUS_PATH: &str = "/org/waywallen/waywallen/Daemon";
const DBUS_IFACE: &str = "org.waywallen.waywallen.Daemon1";

pub fn xdg_state_nimbo_dir() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_STATE_HOME")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg).join("nimbo");
    }
    expand_home("~/.local/state/nimbo")
}

pub fn palette_cache_path() -> PathBuf {
    xdg_state_nimbo_dir().join("wallpaper_palettes.json")
}

pub fn nvim_matugen_colors_path() -> PathBuf {
    xdg_state_nimbo_dir().join("matugen_colors.lua")
}

fn is_explicit_metadata(rating: &str, title: &str) -> bool {
    if rating.eq_ignore_ascii_case("mature") || rating.eq_ignore_ascii_case("adult") {
        return true;
    }
    let t_low = title.to_lowercase();
    t_low.contains("nsfw")
        || t_low.contains("18+")
        || t_low.contains("+18")
        || t_low.contains("r-18")
        || t_low.contains("hentai")
}

fn query_waywallen_current_id() -> Option<String> {
    let out = Command::new("busctl")
        .args([
            "--user",
            "get-property",
            DBUS_DEST,
            DBUS_PATH,
            DBUS_IFACE,
            "CurrentWallpaperId",
        ])
        .stderr(Stdio::null())
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    let stdout = String::from_utf8_lossy(&out.stdout);
    let (_, after_first_quote) = stdout.split_once('"')?;
    let (inner, _) = after_first_quote.rsplit_once('"')?;
    let trimmed = inner.trim();
    if trimmed.is_empty() {
        None
    } else if trimmed.starts_with("we:") {
        Some(trimmed.to_string())
    } else {
        Some(format!("we:{trimmed}"))
    }
}

pub fn discover_wallpapers(repo_root: &Path) -> Vec<WallpaperEntry> {
    let mut entries = Vec::new();
    let mut seen_we_ids = BTreeSet::new();

    // 1A. Consultar base SQLite de waywallen (~/.local/share/waywallen/waywallen-v2.db)
    // Se usa -init /dev/null -batch -noheader -list para ignorar ~/.sqliterc del usuario (.mode box)
    let db_path = expand_home("~/.local/share/waywallen/waywallen-v2.db");
    if db_path.exists() && which_exists("sqlite3") {
        let sql = "\
            SELECT CAST(i.id AS TEXT), \
                   COALESCE(i.external_id, CAST(i.id AS TEXT)), \
                   REPLACE(REPLACE(COALESCE(i.display_name, ''), char(10), ' '), char(9), ' '), \
                   LOWER(COALESCE(i.type, 'scene')), \
                   (l.path || '/' || COALESCE(i.preview_path, '')), \
                   (l.path || '/' || COALESCE(i.path, '')), \
                   COALESCE(i.content_rating, 'Everyone'), \
                   COALESCE((SELECT group_concat(t.name, ',') FROM tag t JOIN item_tag it ON t.id = it.tag_id WHERE it.item_id = i.id), '') \
            FROM item i JOIN library l ON i.library_id = l.id \
            WHERE i.hidden = 0 \
            ORDER BY LOWER(i.display_name);";
        if let Ok(output) = Command::new("sqlite3")
            .args([
                "-init",
                "/dev/null",
                "-batch",
                "-noheader",
                "-list",
                "-separator",
                "\x1f",
                &db_path.to_string_lossy(),
                sql,
            ])
            .output()
            && output.status.success()
        {
            let stdout = String::from_utf8_lossy(&output.stdout);
            for line in stdout.lines() {
                let parts: Vec<&str> = line.split('\x1f').collect();
                if parts.len() < 8 {
                    continue;
                }
                let db_id = parts[0].trim();
                let ext_id = parts[1].trim();
                let title_raw = parts[2].trim();
                let kind_raw = parts[3].trim();
                let prev_raw = parts[4].trim();
                let asset_raw = parts[5].trim();
                let rating_raw = parts[6].trim();
                let tags_raw = parts[7].trim();
                if db_id.is_empty() {
                    continue;
                }
                seen_we_ids.insert(db_id.to_string());
                if !ext_id.is_empty() {
                    seen_we_ids.insert(ext_id.to_string());
                }
                let title = if title_raw.is_empty() {
                    format!("WE #{db_id}")
                } else {
                    title_raw.to_string()
                };
                let rating = if rating_raw.is_empty() {
                    "Everyone".to_string()
                } else {
                    rating_raw.to_string()
                };
                let is_explicit = is_explicit_metadata(&rating, &title);
                let tags: Vec<String> = tags_raw
                    .split(',')
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .map(String::from)
                    .collect();

                entries.push(WallpaperEntry {
                    id: format!("we:{db_id}"),
                    workshop_id: ext_id.to_string(),
                    title,
                    kind: if kind_raw.is_empty() {
                        "scene".to_string()
                    } else {
                        kind_raw.to_string()
                    },
                    backend: WallpaperBackend::WallpaperEngine,
                    preview_path: PathBuf::from(prev_raw),
                    asset_path: PathBuf::from(asset_raw),
                    rating,
                    is_explicit,
                    tags,
                    palette: WallpaperPalette::default(),
                });
            }
        }
    }

    // 1B. Fallback / complemento: Escanear Steam Workshop (Wallpaper Engine AppID 431960)
    let workshop_roots = [
        expand_home("~/.steam/steam/steamapps/workshop/content/431960"),
        expand_home("~/.local/share/Steam/steamapps/workshop/content/431960"),
    ];

    for root in &workshop_roots {
        let Ok(read_dir) = fs::read_dir(root) else {
            continue;
        };
        for dir_entry in read_dir.flatten() {
            let folder = dir_entry.path();
            if !folder.is_dir() {
                continue;
            }
            let Some(workshop_id) = folder.file_name().and_then(|s| s.to_str()) else {
                continue;
            };
            if !workshop_id.chars().all(|c| c.is_ascii_digit()) {
                continue;
            }
            if !seen_we_ids.insert(workshop_id.to_string()) {
                continue;
            }

            let project_json = folder.join("project.json");
            let Ok(raw_json) = fs::read_to_string(&project_json) else {
                continue;
            };

            let meta = parse_project_json(&raw_json);
            let title = if meta.title.is_empty() {
                format!("WE #{workshop_id}")
            } else {
                meta.title
            };
            let kind = if meta.kind.is_empty() {
                "scene".to_string()
            } else {
                meta.kind.to_lowercase()
            };

            let preview_path = if !meta.preview.is_empty() && folder.join(&meta.preview).exists() {
                folder.join(&meta.preview)
            } else if folder.join("preview.jpg").exists() {
                folder.join("preview.jpg")
            } else if folder.join("preview.gif").exists() {
                folder.join("preview.gif")
            } else {
                folder.clone()
            };

            let asset_path = if !meta.file.is_empty() && folder.join(&meta.file).exists() {
                folder.join(&meta.file)
            } else if folder.join("scene.pkg").exists() {
                folder.join("scene.pkg")
            } else {
                folder.clone()
            };

            let rating = if meta.content_rating.is_empty() {
                "Everyone".to_string()
            } else {
                meta.content_rating
            };
            let is_explicit = is_explicit_metadata(&rating, &title);

            entries.push(WallpaperEntry {
                id: format!("we:{workshop_id}"),
                workshop_id: workshop_id.to_string(),
                title,
                kind,
                backend: WallpaperBackend::WallpaperEngine,
                preview_path,
                asset_path,
                rating,
                is_explicit,
                tags: meta.tags,
                palette: WallpaperPalette::default(),
            });
        }
    }

    // 2. Escanear fondos estáticos del usuario y del repositorio (deduplicando .svg frente a .png hermano)
    let static_roots = [
        repo_root.join("dots/wallpapers"),
        expand_home("~/.local/share/nimbo/wallpapers"),
        expand_home("~/.local/share/wallpapers"),
        expand_home("~/Pictures/Wallpapers"),
        expand_home("~/Imágenes/Wallpapers"),
    ];
    discover_static_wallpapers_into(&static_roots, &mut entries);

    entries.sort_by_key(|a| a.title.to_lowercase());
    entries
}

pub fn discover_static_wallpapers_into(static_roots: &[PathBuf], entries: &mut Vec<WallpaperEntry>) {
    let mut seen_files = BTreeSet::new();
    let mut seen_static_ids = BTreeSet::new();

    for root in static_roots {
        let Ok(read_dir) = fs::read_dir(root) else {
            continue;
        };
        let mut dir_files: Vec<PathBuf> = read_dir.flatten().map(|e| e.path()).collect();
        // Ordenar priorizando formatos rasterizados (.png/.jpg/.jpeg/.webp) antes que .svg
        // para que cuando coexisten foo.png y foo.svg gane siempre el rasterizado.
        dir_files.sort_by(|a, b| {
            let stem_a = a.file_stem().and_then(|s| s.to_str()).unwrap_or("");
            let stem_b = b.file_stem().and_then(|s| s.to_str()).unwrap_or("");
            let is_svg_a = a
                .extension()
                .and_then(|e| e.to_str())
                .is_some_and(|e| e.eq_ignore_ascii_case("svg"));
            let is_svg_b = b
                .extension()
                .and_then(|e| e.to_str())
                .is_some_and(|e| e.eq_ignore_ascii_case("svg"));
            stem_a
                .cmp(stem_b)
                .then_with(|| is_svg_a.cmp(&is_svg_b))
                .then_with(|| a.cmp(b))
        });

        for path in dir_files {
            if !path.is_file() {
                continue;
            }
            let Some(ext) = path.extension().and_then(|e| e.to_str()) else {
                continue;
            };
            let ext_low = ext.to_ascii_lowercase();
            if !matches!(ext_low.as_str(), "jpg" | "jpeg" | "png" | "webp" | "svg") {
                continue;
            }
            let canon = fs::canonicalize(&path).unwrap_or_else(|_| path.clone());
            if !seen_files.insert(canon) {
                continue;
            }
            let stem = path
                .file_stem()
                .and_then(|s| s.to_str())
                .unwrap_or("wallpaper")
                .to_string();
            let entry_id = format!("static:{stem}");
            if !seen_static_ids.insert(entry_id.clone()) {
                continue;
            }

            let preview_path = if ext_low == "svg" {
                resolve_svg_or_raster_target(&path).unwrap_or_else(|| path.clone())
            } else {
                path.clone()
            };

            let is_explicit = is_explicit_metadata("Everyone", &stem);

            entries.push(WallpaperEntry {
                id: entry_id,
                workshop_id: stem.clone(),
                title: stem,
                kind: "image".to_string(),
                backend: WallpaperBackend::StaticImage,
                preview_path,
                asset_path: path,
                rating: "Everyone".to_string(),
                is_explicit,
                tags: vec!["Static".to_string()],
                palette: WallpaperPalette::default(),
            });
        }
    }
}

/// Construye el catálogo completo fusionado (Waywallen + estáticos) poblando las paletas dinámicas
/// desde `$XDG_STATE_HOME/nimbo/wallpaper_palettes.json` y extrayendo en paralelo cualquier novedad.
pub fn build_wallpaper_catalog(repo_root: &Path) -> WallpaperCatalog {
    let mut items = discover_wallpapers(repo_root);
    let cache_file = palette_cache_path();
    populate_catalog_palettes(&mut items, &cache_file);

    let current_id = query_waywallen_current_id().unwrap_or_else(|| {
        let cfg = theme::load_nimbo_config(repo_root);
        cfg.wallpaper
    });

    WallpaperCatalog { current_id, items }
}

fn cache_key_for_file(path: &Path) -> Option<String> {
    let meta = fs::metadata(path).ok()?;
    if !meta.is_file() {
        return None;
    }
    let canon = fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf());
    let mtime = meta
        .modified()
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map(|d| d.as_secs())
        .unwrap_or(0);
    let size = meta.len();
    Some(format!("{}|{}|{}", canon.display(), mtime, size))
}

fn load_palette_cache(cache_path: &Path) -> BTreeMap<String, WallpaperPalette> {
    let mut map = BTreeMap::new();
    let Ok(raw) = fs::read_to_string(cache_path) else {
        return map;
    };
    let Ok(parsed) = parse_json(&raw) else {
        return map;
    };
    let Some(obj) = parsed.as_object() else {
        return map;
    };
    for (k, v) in obj {
        if let Some(pal) = WallpaperPalette::from_json_value(v) {
            map.insert(k.clone(), pal);
        }
    }
    map
}

fn save_palette_cache(cache_path: &Path, cache: &BTreeMap<String, WallpaperPalette>) {
    let Some(parent) = cache_path.parent() else {
        return;
    };
    if fs::create_dir_all(parent).is_err() {
        return;
    }
    let mut body = String::from("{\n");
    for (idx, (k, pal)) in cache.iter().enumerate() {
        if idx > 0 {
            body.push_str(",\n");
        }
        body.push_str("  \"");
        body.push_str(&json_escape(k));
        body.push_str("\": ");
        body.push_str(&pal.to_json());
    }
    body.push_str("\n}\n");

    let tmp_path = PathBuf::from(format!("{}.tmp.{}", cache_path.display(), std::process::id()));
    if let Ok(mut f) = fs::File::create(&tmp_path) {
        if f.write_all(body.as_bytes())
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

pub fn populate_catalog_palettes(items: &mut [WallpaperEntry], cache_path: &Path) {
    let mut cache = load_palette_cache(cache_path);
    let mut missing_jobs: Vec<(usize, String, PathBuf)> = Vec::new();

    for (idx, entry) in items.iter_mut().enumerate() {
        let target_img = resolve_svg_or_raster_target(&entry.preview_path)
            .unwrap_or_else(|| entry.preview_path.clone());
        let Some(key) = cache_key_for_file(&target_img) else {
            entry.palette = WallpaperPalette::default();
            continue;
        };
        if let Some(cached) = cache.get(&key) {
            entry.palette = cached.clone();
        } else {
            missing_jobs.push((idx, key, target_img));
        }
    }

    if missing_jobs.is_empty() {
        return;
    }

    // Extraer paletas nuevas en paralelo usando std::thread::scope (hasta 8 hilos, 0 crates externos)
    let workers = missing_jobs.len().clamp(1, 8);
    let chunk_size = missing_jobs.len().div_ceil(workers);
    let mut computed: Vec<(usize, String, WallpaperPalette)> =
        Vec::with_capacity(missing_jobs.len());

    thread::scope(|s| {
        let mut handles = Vec::new();
        for chunk in missing_jobs.chunks(chunk_size) {
            handles.push(s.spawn(move || {
                let mut local = Vec::with_capacity(chunk.len());
                for (idx, key, path) in chunk {
                    let pal = decode_and_extract_palette(path).unwrap_or_default();
                    local.push((*idx, key.clone(), pal));
                }
                local
            }));
        }
        for h in handles {
            if let Ok(part) = h.join() {
                computed.extend(part);
            }
        }
    });

    for (idx, key, pal) in computed {
        items[idx].palette = pal.clone();
        cache.insert(key, pal);
    }

    save_palette_cache(cache_path, &cache);
}

/// Extrae o recupera de caché (`$XDG_STATE_HOME/nimbo/wallpaper_palettes.json`) la paleta dinámica
/// para una ruta de archivo o un ID de catálogo (`we:ID` / `static:nombre`).
pub fn extract_wallpaper_palette_with_cache(
    repo_root: &Path,
    target_path_or_id: &str,
    cache_path: &Path,
) -> Result<WallpaperPalette, String> {
    let direct_expanded = expand_home(target_path_or_id);
    let target_file = if direct_expanded.is_file() {
        direct_expanded
    } else if repo_root.join(target_path_or_id).is_file() {
        repo_root.join(target_path_or_id)
    } else {
        let catalog = discover_wallpapers(repo_root);
        let clean = target_path_or_id
            .strip_prefix("we:")
            .unwrap_or(target_path_or_id);
        let found = catalog.iter().find(|w| {
            w.id == target_path_or_id
                || w.id.strip_prefix("we:") == Some(clean)
                || (!w.workshop_id.is_empty() && w.workshop_id == clean)
                || w.asset_path.to_string_lossy() == target_path_or_id
                || w.preview_path.to_string_lossy() == target_path_or_id
        });
        let Some(entry) = found else {
            return Err(format!(
                "No existe el archivo ni wallpaper '{}'",
                target_path_or_id
            ));
        };
        entry.preview_path.clone()
    };

    let effective_img =
        resolve_svg_or_raster_target(&target_file).unwrap_or_else(|| target_file.clone());
    let Some(key) = cache_key_for_file(&effective_img) else {
        return Ok(WallpaperPalette::default());
    };

    let mut cache = load_palette_cache(cache_path);
    if let Some(hit) = cache.get(&key) {
        return Ok(hit.clone());
    }

    let pal = decode_and_extract_palette(&effective_img).unwrap_or_default();
    cache.insert(key, pal.clone());
    save_palette_cache(cache_path, &cache);
    Ok(pal)
}

pub fn extract_wallpaper_palette(
    repo_root: &Path,
    target_path_or_id: &str,
) -> Result<WallpaperPalette, String> {
    let cache_path = palette_cache_path();
    extract_wallpaper_palette_with_cache(repo_root, target_path_or_id, &cache_path)
}

fn decode_image_to_ppm(path: &Path) -> Option<Vec<u8>> {
    let is_svg = path
        .extension()
        .and_then(|e| e.to_str())
        .is_some_and(|e| e.eq_ignore_ascii_case("svg"));

    // Si es .svg y rsvg-convert está disponible, renderizar a PNG en memoria y convertir a PPM P6
    if is_svg
        && which_exists("rsvg-convert")
        && let Ok(rsvg_out) = Command::new("rsvg-convert")
            .args(["-w", "48", "-h", "48"])
            .arg(path)
            .stderr(Stdio::null())
            .output()
        && rsvg_out.status.success()
        && !rsvg_out.stdout.is_empty()
        && let Some(ppm) = pipe_bytes_through_magick(&rsvg_out.stdout)
    {
        return Some(ppm);
    }

    let magick_bin = if which_exists("magick") {
        "magick"
    } else if which_exists("convert") {
        "convert"
    } else {
        return None;
    };

    // Selector [0] toma el primer fotograma en GIF/WebP animados sin decodificar toda la animación
    let first_frame_spec = format!("{}[0]", path.display());
    if let Ok(out) = Command::new(magick_bin)
        .args([&first_frame_spec, "-resize", "48x48!", "-depth", "8", "ppm:-"])
        .stderr(Stdio::null())
        .output()
        && out.status.success()
        && out.stdout.starts_with(b"P6")
    {
        return Some(out.stdout);
    }

    if let Ok(out) = Command::new(magick_bin)
        .arg(path)
        .args(["-resize", "48x48!", "-depth", "8", "ppm:-"])
        .stderr(Stdio::null())
        .output()
        && out.status.success()
        && out.stdout.starts_with(b"P6")
    {
        return Some(out.stdout);
    }

    None
}

fn pipe_bytes_through_magick(png_bytes: &[u8]) -> Option<Vec<u8>> {
    let magick_bin = if which_exists("magick") {
        "magick"
    } else if which_exists("convert") {
        "convert"
    } else {
        return None;
    };

    let mut child = Command::new(magick_bin)
        .args(["png:-", "-resize", "48x48!", "-depth", "8", "ppm:-"])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .ok()?;

    if let Some(mut stdin) = child.stdin.take() {
        let _ = stdin.write_all(png_bytes);
    }
    let out = child.wait_with_output().ok()?;
    if out.status.success() && out.stdout.starts_with(b"P6") {
        Some(out.stdout)
    } else {
        None
    }
}

fn decode_and_extract_palette(path: &Path) -> Option<WallpaperPalette> {
    let ppm_bytes = decode_image_to_ppm(path)?;
    let (_, _, rgb) = parse_ppm_p6(&ppm_bytes)?;
    Some(extract_palette_from_rgb(&rgb))
}

/// Parser binario Netpbm PPM `P6` en Rust puro (0 dependencias externas).
/// Soporta comentarios `# ...` en la cabecera y profundidad de 8 o 16 bits.
pub fn parse_ppm_p6(bytes: &[u8]) -> Option<(usize, usize, Vec<u8>)> {
    if bytes.len() < 7 || &bytes[0..2] != b"P6" || !bytes[2].is_ascii_whitespace() {
        return None;
    }
    let mut pos = 2;

    let skip_ws_and_comments = |p: &mut usize| {
        while *p < bytes.len() {
            if bytes[*p].is_ascii_whitespace() {
                *p += 1;
            } else if bytes[*p] == b'#' {
                while *p < bytes.len() && bytes[*p] != b'\n' {
                    *p += 1;
                }
            } else {
                break;
            }
        }
    };

    let read_usize_token = |p: &mut usize| -> Option<usize> {
        skip_ws_and_comments(p);
        let start = *p;
        while *p < bytes.len() && bytes[*p].is_ascii_digit() {
            *p += 1;
        }
        if *p == start {
            return None;
        }
        std::str::from_utf8(&bytes[start..*p]).ok()?.parse().ok()
    };

    let width = read_usize_token(&mut pos)?;
    let height = read_usize_token(&mut pos)?;
    let maxval = read_usize_token(&mut pos)?;

    if width == 0 || height == 0 || maxval == 0 || maxval > 65535 {
        return None;
    }

    // Tras maxval, la especificación Netpbm P6 exige exactamente un carácter de espacio en blanco
    // (descartando antes comentarios opcionales si apareciesen).
    while pos < bytes.len() && bytes[pos] == b'#' {
        while pos < bytes.len() && bytes[pos] != b'\n' {
            pos += 1;
        }
    }
    if pos >= bytes.len() || !bytes[pos].is_ascii_whitespace() {
        return None;
    }
    pos += 1;

    let pixel_count = width.checked_mul(height)?;
    let channel_count = pixel_count.checked_mul(3)?;

    if maxval <= 255 {
        if bytes.len() < pos + channel_count {
            return None;
        }
        let raw = &bytes[pos..pos + channel_count];
        if maxval == 255 {
            Some((width, height, raw.to_vec()))
        } else {
            let scaled = raw
                .iter()
                .map(|&b| ((b as u32 * 255) / maxval as u32).min(255) as u8)
                .collect();
            Some((width, height, scaled))
        }
    } else {
        let byte_len = channel_count.checked_mul(2)?;
        if bytes.len() < pos + byte_len {
            return None;
        }
        let raw16 = &bytes[pos..pos + byte_len];
        let mut out = Vec::with_capacity(channel_count);
        for &pair in raw16.as_chunks::<2>().0 {
            let v16 = u16::from_be_bytes(pair) as u32;
            out.push(((v16 * 255) / maxval as u32).min(255) as u8);
        }
        Some((width, height, out))
    }
}

pub fn rgb_to_hsv(r: u8, g: u8, b: u8) -> (f64, f64, f64) {
    let rf = r as f64 / 255.0;
    let gf = g as f64 / 255.0;
    let bf = b as f64 / 255.0;
    let max_c = rf.max(gf).max(bf);
    let min_c = rf.min(gf).min(bf);
    let delta = max_c - min_c;

    let v = max_c;
    if max_c <= 1e-9 || delta <= 1e-9 {
        return (0.0, 0.0, v);
    }
    let s = delta / max_c;
    let mut h = if (max_c - rf).abs() <= 1e-9 {
        ((gf - bf) / delta).rem_euclid(6.0)
    } else if (max_c - gf).abs() <= 1e-9 {
        ((bf - rf) / delta) + 2.0
    } else {
        ((rf - gf) / delta) + 4.0
    };
    h /= 6.0;
    (h.clamp(0.0, 1.0), s.clamp(0.0, 1.0), v.clamp(0.0, 1.0))
}

pub fn hsv_to_rgb(h: f64, s: f64, v: f64) -> (u8, u8, u8) {
    let s = s.clamp(0.0, 1.0);
    let v = v.clamp(0.0, 1.0);
    if s <= 1e-9 {
        let gray = (v * 255.0).round().clamp(0.0, 255.0) as u8;
        return (gray, gray, gray);
    }
    let h6 = (h.rem_euclid(1.0)) * 6.0;
    let i = h6.floor() as i32;
    let f = h6 - (i as f64);
    let p = v * (1.0 - s);
    let q = v * (1.0 - s * f);
    let t = v * (1.0 - s * (1.0 - f));
    let (rf, gf, bf) = match i.rem_euclid(6) {
        0 => (v, t, p),
        1 => (q, v, p),
        2 => (p, v, t),
        3 => (p, q, v),
        4 => (t, p, v),
        _ => (v, p, q),
    };
    (
        (rf * 255.0).round().clamp(0.0, 255.0) as u8,
        (gf * 255.0).round().clamp(0.0, 255.0) as u8,
        (bf * 255.0).round().clamp(0.0, 255.0) as u8,
    )
}

fn mix_rgb(c1: (u8, u8, u8), c2: (u8, u8, u8), t: f64) -> (u8, u8, u8) {
    let inv = 1.0 - t;
    let r = (c1.0 as f64 * inv + c2.0 as f64 * t).round().clamp(0.0, 255.0) as u8;
    let g = (c1.1 as f64 * inv + c2.1 as f64 * t).round().clamp(0.0, 255.0) as u8;
    let b = (c1.2 as f64 * inv + c2.2 as f64 * t).round().clamp(0.0, 255.0) as u8;
    (r, g, b)
}

fn rgb_to_hex(rgb: (u8, u8, u8)) -> String {
    format!("#{:02X}{:02X}{:02X}", rgb.0, rgb.1, rgb.2)
}

/// Extrae el color de acento vibrante dominante y las rampas tonales `dark`/`light`
/// directamente desde bytes RGB8 (paridad matemática exacta con `NimboTheme.qml`).
pub fn extract_palette_from_rgb(rgb_bytes: &[u8]) -> WallpaperPalette {
    if rgb_bytes.len() < 3 {
        return WallpaperPalette::default();
    }

    #[derive(Clone, Copy)]
    struct Cluster {
        count: u32,
        rgb: (u8, u8, u8),
        hsv: (f64, f64, f64),
        lum: f64,
    }

    #[derive(Default)]
    struct BucketAccum {
        count: u32,
        sum_r: u64,
        sum_g: u64,
        sum_b: u64,
    }

    let mut buckets: BTreeMap<(u8, u8, u8), BucketAccum> = BTreeMap::new();
    for &[r, g, b] in rgb_bytes.as_chunks::<3>().0 {
        let key = (r / 24, g / 24, b / 24);
        let entry = buckets.entry(key).or_default();
        entry.count += 1;
        entry.sum_r += r as u64;
        entry.sum_g += g as u64;
        entry.sum_b += b as u64;
    }

    let mut clusters: Vec<Cluster> = buckets
        .values()
        .map(|bkt| {
            let c = bkt.count;
            let r = (bkt.sum_r / c as u64) as u8;
            let g = (bkt.sum_g / c as u64) as u8;
            let b = (bkt.sum_b / c as u64) as u8;
            let hsv = rgb_to_hsv(r, g, b);
            let lum = 0.2126 * (r as f64) + 0.7152 * (g as f64) + 0.0722 * (b as f64);
            Cluster {
                count: c,
                rgb: (r, g, b),
                hsv,
                lum,
            }
        })
        .collect();

    if clusters.is_empty() {
        return WallpaperPalette::default();
    }

    clusters.sort_by(|a, b| {
        b.count
            .cmp(&a.count)
            .then_with(|| b.rgb.cmp(&a.rgb))
    });

    let primary = clusters[0];
    let is_dark = primary.lum < 135.0;
    let (pr, pg, pb) = (
        primary.rgb.0 as f64,
        primary.rgb.1 as f64,
        primary.rgb.2 as f64,
    );

    let mut best_comp: Option<Cluster> = None;
    let mut best_score = -1.0_f64;

    for cl in clusters.iter().skip(1).take(49) {
        let (r, g, b) = (cl.rgb.0 as f64, cl.rgb.1 as f64, cl.rgb.2 as f64);
        let (_, s, v) = cl.hsv;
        let dist = ((r - pr).powi(2) + (g - pg).powi(2) + (b - pb).powi(2)).sqrt();
        if dist < 48.0 || v < 0.24 {
            continue;
        }
        let sc = (cl.count as f64).powf(0.35)
            * (0.2 + s * 2.5)
            * (0.3 + v * 1.2)
            * (dist / 255.0);
        if sc > best_score {
            best_score = sc;
            best_comp = Some(*cl);
        }
    }

    let comp = best_comp.unwrap_or_else(|| clusters.get(1).copied().unwrap_or(primary));
    let (ch, cs_raw, cv_raw) = comp.hsv;
    let cv = cv_raw.clamp(0.68, 0.86);
    let cs = if cs_raw > 0.12 {
        cs_raw.clamp(0.55, 0.88)
    } else {
        cs_raw.max(0.35)
    };
    let accent_rgb = hsv_to_rgb(ch, cs, cv);

    let (ph, ps, _) = primary.hsv;
    let ps_tint = (if is_dark && ps > 0.08 {
        ps
    } else {
        cs * 0.22
    })
    .min(0.24);
    let ph_tint = if is_dark && ps > 0.08 { ph } else { ch };

    let d_base = hsv_to_rgb(ph_tint, ps_tint, 0.125);
    let d_bar = hsv_to_rgb(ph_tint, ps_tint, 0.105);
    let d_card = hsv_to_rgb(ph_tint, ps_tint * 0.95, 0.17);
    let d_elev = hsv_to_rgb(ph_tint, ps_tint * 0.90, 0.215);
    let d_mute = hsv_to_rgb(ph_tint, ps_tint * 0.85, 0.25);
    let d_bord = mix_rgb(d_card, accent_rgb, 0.16);
    let d_soft = mix_rgb(d_base, accent_rgb, 0.22);

    let lb_s = (cs * 0.10).clamp(0.02, 0.07);
    let l_base = hsv_to_rgb(ch, lb_s, 0.965);
    let l_bar = hsv_to_rgb(ch, lb_s * 1.1, 0.945);
    let l_card = hsv_to_rgb(ch, lb_s * 1.25, 0.92);
    let l_elev = hsv_to_rgb(ch, lb_s * 1.4, 0.89);
    let l_mute = hsv_to_rgb(ch, lb_s * 1.5, 0.87);
    let l_bord = mix_rgb(l_card, accent_rgb, 0.16);
    let l_soft = mix_rgb(l_base, accent_rgb, 0.18);

    WallpaperPalette {
        is_dark,
        primary_hex: if is_dark {
            rgb_to_hex(d_base)
        } else {
            rgb_to_hex(l_base)
        },
        accent_hex: rgb_to_hex(accent_rgb),
        dark: SurfaceRamp {
            base: rgb_to_hex(d_base),
            bar: rgb_to_hex(d_bar),
            card: rgb_to_hex(d_card),
            elevated: rgb_to_hex(d_elev),
            muted: rgb_to_hex(d_mute),
            border: rgb_to_hex(d_bord),
            accent_soft: rgb_to_hex(d_soft),
        },
        light: SurfaceRamp {
            base: rgb_to_hex(l_base),
            bar: rgb_to_hex(l_bar),
            card: rgb_to_hex(l_card),
            elevated: rgb_to_hex(l_elev),
            muted: rgb_to_hex(l_mute),
            border: rgb_to_hex(l_bord),
            accent_soft: rgb_to_hex(l_soft),
        },
    }
}

fn atomic_write_text(path: &Path, content: &str) -> bool {
    let Some(parent) = path.parent() else {
        return false;
    };
    if fs::create_dir_all(parent).is_err() {
        return false;
    }
    let tmp = PathBuf::from(format!("{}.tmp.{}", path.display(), std::process::id()));
    if let Ok(mut f) = fs::File::create(&tmp) {
        if f.write_all(content.as_bytes())
            .and_then(|()| f.sync_all())
            .is_ok()
        {
            drop(f);
            return fs::rename(&tmp, path).is_ok();
        }
        let _ = fs::remove_file(&tmp);
    }
    false
}

fn parse_hex_rgb(hex: &str) -> Option<(u8, u8, u8)> {
    let h = hex.trim().strip_prefix('#').unwrap_or(hex.trim());
    if h.len() != 6 || !h.chars().all(|c| c.is_ascii_hexdigit()) {
        return None;
    }
    let r = u8::from_str_radix(&h[0..2], 16).ok()?;
    let g = u8::from_str_radix(&h[2..4], 16).ok()?;
    let b = u8::from_str_radix(&h[4..6], 16).ok()?;
    Some((r, g, b))
}

/// Construye una rampa completa de superficies oscuras/claras a partir de un hex de acento.
pub fn palette_from_accent_hex(accent_hex: &str, is_dark: bool) -> WallpaperPalette {
    let acc_rgb = parse_hex_rgb(accent_hex).unwrap_or((66, 133, 244));
    let (ch, cs, _) = rgb_to_hsv(acc_rgb.0, acc_rgb.1, acc_rgb.2);
    let ps_tint = (cs * 0.22).min(0.24);

    let d_base = hsv_to_rgb(ch, ps_tint, 0.125);
    let d_bar = hsv_to_rgb(ch, ps_tint, 0.105);
    let d_card = hsv_to_rgb(ch, ps_tint * 0.95, 0.17);
    let d_elev = hsv_to_rgb(ch, ps_tint * 0.90, 0.215);
    let d_mute = hsv_to_rgb(ch, ps_tint * 0.85, 0.25);
    let d_bord = mix_rgb(d_card, acc_rgb, 0.16);
    let d_soft = mix_rgb(d_base, acc_rgb, 0.22);

    let lb_s = (cs * 0.10).clamp(0.02, 0.07);
    let l_base = hsv_to_rgb(ch, lb_s, 0.965);
    let l_bar = hsv_to_rgb(ch, lb_s * 1.1, 0.945);
    let l_card = hsv_to_rgb(ch, lb_s * 1.25, 0.92);
    let l_elev = hsv_to_rgb(ch, lb_s * 1.4, 0.89);
    let l_mute = hsv_to_rgb(ch, lb_s * 1.5, 0.87);
    let l_bord = mix_rgb(l_card, acc_rgb, 0.16);
    let l_soft = mix_rgb(l_base, acc_rgb, 0.18);

    WallpaperPalette {
        is_dark,
        primary_hex: if is_dark {
            rgb_to_hex(d_base)
        } else {
            rgb_to_hex(l_base)
        },
        accent_hex: rgb_to_hex(acc_rgb),
        dark: SurfaceRamp {
            base: rgb_to_hex(d_base),
            bar: rgb_to_hex(d_bar),
            card: rgb_to_hex(d_card),
            elevated: rgb_to_hex(d_elev),
            muted: rgb_to_hex(d_mute),
            border: rgb_to_hex(d_bord),
            accent_soft: rgb_to_hex(d_soft),
        },
        light: SurfaceRamp {
            base: rgb_to_hex(l_base),
            bar: rgb_to_hex(l_bar),
            card: rgb_to_hex(l_card),
            elevated: rgb_to_hex(l_elev),
            muted: rgb_to_hex(l_mute),
            border: rgb_to_hex(l_bord),
            accent_soft: rgb_to_hex(l_soft),
        },
    }
}

/// Escribe atómicamente `$XDG_STATE_HOME/nimbo/matugen_colors.lua` sin tocar jamás `dots/nvim/`.
pub fn write_nvim_state_colors(palette: &WallpaperPalette) {
    let _ = atomic_write_text(&nvim_matugen_colors_path(), &palette.to_nvim_lua());
}

/// Sincroniza archivos de paleta satélite (`kitty`, `btop`, `vesktop`, `spicetify`, `gtk`) en rutas indicadas.
pub fn sync_satellite_apps_in(
    state_dir: &Path,
    config_home: &Path,
    palette: &WallpaperPalette,
    signal_live_apps: bool,
) -> Vec<PathBuf> {
    let mut written = Vec::new();
    let specs = [
        (state_dir.join("kitty-colors.conf"), palette.to_kitty_conf()),
        (state_dir.join("btop-nimbo.theme"), palette.to_btop_theme()),
        (
            state_dir.join("vesktop-nimbo.theme.css"),
            palette.to_vesktop_css(),
        ),
        (
            state_dir.join("spicetify-nimbo.ini"),
            palette.to_spicetify_ini(),
        ),
        (
            state_dir.join("gtk-colors.css"),
            palette.to_gtk_css(palette.is_dark),
        ),
    ];
    for (dest, body) in &specs {
        if atomic_write_text(dest, body) {
            written.push(dest.clone());
        }
    }

    // btop busca temas en ~/.config/btop/themes/<nombre>.theme
    let btop_cfg = config_home.join("btop");
    if btop_cfg.is_dir() || config_home.join("btop/btop.conf").exists() {
        let btop_theme = btop_cfg.join("themes/nimbo.theme");
        if atomic_write_text(&btop_theme, &specs[1].1) {
            written.push(btop_theme);
        }
    }

    for vesktop_dir in [
        config_home.join("vesktop/themes"),
        config_home.join("Vencord/themes"),
    ] {
        if vesktop_dir.is_dir() {
            let dest = vesktop_dir.join("nimbo-dynamic.theme.css");
            if atomic_write_text(&dest, &specs[2].1) {
                written.push(dest);
            }
        }
    }

    let spice_themes = config_home.join("spicetify/Themes");
    if spice_themes.is_dir() {
        let dest = spice_themes.join("nimbo/color.ini");
        if atomic_write_text(&dest, &specs[3].1) {
            written.push(dest);
        }
    }

    if signal_live_apps && which_exists("pkill") {
        let _ = Command::new("pkill")
            .args(["-USR1", "-x", "kitty"])
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status();
        let _ = Command::new("pkill")
            .args(["-USR2", "-x", "btop"])
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status();
    }

    written
}

fn xdg_config_home_dir() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_CONFIG_HOME")
        && !xdg.trim().is_empty()
    {
        PathBuf::from(xdg)
    } else {
        expand_home("~/.config")
    }
}

/// Sincroniza paletas satélite usando `$XDG_STATE_HOME/nimbo` y `~/.config` reales.
pub fn sync_satellite_apps_from_palette(palette: &WallpaperPalette) -> Vec<PathBuf> {
    let state_dir = xdg_state_nimbo_dir();
    let config_home = xdg_config_home_dir();
    sync_satellite_apps_in(&state_dir, &config_home, palette, true)
}

/// Resuelve la paleta efectiva de la configuración activa (`dynamic_colors`, `color_scheme`, `accent`, `theme`).
pub fn palette_for_config(repo_root: &Path) -> WallpaperPalette {
    let cfg = theme::load_nimbo_config(repo_root);
    let is_dark = cfg.theme != "light";
    if !cfg.dynamic_colors && !cfg.color_scheme.eq_ignore_ascii_case("custom")
        && let Some(mut pal) = palette_for_scheme(&cfg.color_scheme)
    {
        pal.is_dark = is_dark;
        return pal;
    }
    #[cfg(not(test))]
    if cfg.dynamic_colors && !cfg.wallpaper.trim().is_empty()
        && let Ok(mut pal) =
            extract_wallpaper_palette_with_cache(repo_root, &cfg.wallpaper, &palette_cache_path())
    {
        pal.is_dark = is_dark;
        if parse_hex_rgb(&cfg.accent).is_some() {
            pal.accent_hex = cfg.accent.to_ascii_uppercase();
        }
        return pal;
    }
    palette_from_accent_hex(&cfg.accent, is_dark)
}

/// Sincroniza `matugen_colors.lua` y todas las paletas satélite en rutas explícitas según `nimbo.conf`.
pub fn sync_satellite_apps_for_config_in(
    repo_root: &Path,
    state_dir: &Path,
    config_home: &Path,
    signal_live_apps: bool,
) -> Vec<PathBuf> {
    let pal = palette_for_config(repo_root);
    let mut written = Vec::new();
    let nvim_path = state_dir.join("matugen_colors.lua");
    if atomic_write_text(&nvim_path, &pal.to_nvim_lua()) {
        written.push(nvim_path);
    }
    written.extend(sync_satellite_apps_in(
        state_dir,
        config_home,
        &pal,
        signal_live_apps,
    ));
    written
}

/// Sincroniza paletas satélite a partir de la configuración activa de Nimbo (`tema` + `color_scheme` + `acento`).
pub fn sync_satellite_apps_for_config(repo_root: &Path) -> Vec<PathBuf> {
    #[cfg_attr(test, allow(unused_mut))]
    let mut written = sync_satellite_apps_for_config_in(
        repo_root,
        &xdg_state_nimbo_dir(),
        &xdg_config_home_dir(),
        true,
    );
    #[cfg(not(test))]
    {
        let greeter_rep = crate::greeter::sync_greeter_for_config(repo_root);
        written.extend(greeter_rep.written);
    }
    written
}

#[cfg(not(test))]
pub fn sync_hyprland_borders_for_palette(palette: &WallpaperPalette) {
    if std::env::var_os("HYPRLAND_INSTANCE_SIGNATURE").is_none() || !which_exists("hyprctl") {
        return;
    }
    let clean_acc = palette
        .accent_hex
        .trim()
        .trim_start_matches('#')
        .to_ascii_lowercase();
    let raw_border = if palette.is_dark {
        &palette.dark.border
    } else {
        &palette.light.border
    };
    let clean_brd = raw_border
        .trim()
        .trim_start_matches('#')
        .to_ascii_lowercase();
    if clean_acc.len() != 6 || !clean_acc.chars().all(|c| c.is_ascii_hexdigit()) {
        return;
    }
    let inactive_hex = if clean_brd.len() == 6 && clean_brd.chars().all(|c| c.is_ascii_hexdigit()) {
        clean_brd.as_str()
    } else {
        "303940"
    };
    let lua = format!(
        "hl.config({{ general = {{ ['col.active_border'] = 'rgba({clean_acc}e6)', ['col.inactive_border'] = 'rgba({inactive_hex}aa)' }} }})"
    );
    let _ = Command::new("hyprctl")
        .args(["eval", &lua])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
}

#[cfg(test)]
pub fn sync_hyprland_borders_for_palette(_palette: &WallpaperPalette) {}

/// Para un archivo `.svg`, devuelve la ruta del `.png` hermano (`tinta.png` junto a `tinta.svg`)
/// si existe; si no existe, devuelve `None` para omitir `matugen` limpiamente.
/// Para formatos rasterizados (`.png`, `.jpg`, `.jpeg`, `.webp`, `.gif`), devuelve `Some(path)`.
pub fn resolve_svg_or_raster_target(path: &Path) -> Option<PathBuf> {
    let ext_low = path
        .extension()
        .and_then(|e| e.to_str())
        .map(|s| s.to_ascii_lowercase())
        .unwrap_or_default();
    if ext_low == "svg" {
        let png_sibling = path.with_extension("png");
        if png_sibling.is_file() {
            return Some(png_sibling);
        }
        let png_upper = path.with_extension("PNG");
        if png_upper.is_file() {
            return Some(png_upper);
        }
        None
    } else if path.is_file() {
        Some(path.to_path_buf())
    } else {
        None
    }
}

/// Extrae el color hexadecimal `#RRGGBB` del campo `"accent"` generado por Matugen.
pub fn parse_accent_override_json(raw: &str) -> Option<String> {
    if let Ok(val) = parse_json(raw)
        && let Some(acc) = val.get("accent").and_then(JsonValue::as_str)
        && let Some(hex) = acc.strip_prefix('#')
        && hex.len() == 6
        && hex.chars().all(|c| c.is_ascii_hexdigit())
    {
        return Some(format!("#{}", hex.to_ascii_uppercase()));
    }
    for line in raw.lines() {
        let trimmed = line.trim().trim_end_matches(',');
        let Some((k_raw, v_raw)) = trimmed.split_once(':') else {
            continue;
        };
        let key = k_raw.trim().trim_matches('{').trim().trim_matches('"');
        if key != "accent" {
            continue;
        }
        let val = v_raw
            .trim()
            .trim_end_matches('}')
            .trim()
            .trim_end_matches(',')
            .trim()
            .trim_matches('"');
        if let Some(hex) = val.strip_prefix('#')
            && hex.len() == 6
            && hex.chars().all(|c| c.is_ascii_hexdigit())
        {
            return Some(format!("#{}", hex.to_ascii_uppercase()));
        }
    }
    None
}

#[derive(Debug, Default, PartialEq, Eq)]
pub struct ProjectMeta {
    pub title: String,
    pub kind: String,
    pub preview: String,
    pub file: String,
    pub content_rating: String,
    pub tags: Vec<String>,
}

/// Parser libre de dependencias para `project.json` de Wallpaper Engine.
pub fn parse_project_json(raw: &str) -> ProjectMeta {
    if let Ok(val) = parse_json(raw)
        && let Some(obj) = val.as_object()
    {
        let get_s = |k: &str| {
            obj.get(k)
                .and_then(JsonValue::as_str)
                .unwrap_or("")
                .to_string()
        };
        let tags = obj
            .get("tags")
            .and_then(JsonValue::as_array)
            .map(|arr| {
                arr.iter()
                    .filter_map(JsonValue::as_str)
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .map(String::from)
                    .collect()
            })
            .unwrap_or_default();
        return ProjectMeta {
            title: get_s("title"),
            kind: get_s("type"),
            preview: get_s("preview"),
            file: get_s("file"),
            content_rating: get_s("contentrating"),
            tags,
        };
    }

    let mut meta = ProjectMeta::default();
    let mut depth: i32 = 0;

    for line in raw.lines() {
        let trimmed = line.trim();
        let depth_before = depth;
        for ch in trimmed.chars() {
            match ch {
                '{' => depth += 1,
                '}' => depth -= 1,
                _ => {}
            }
        }
        if depth_before != 1 {
            continue;
        }
        let clean = trimmed.trim_end_matches(',');
        let Some((k_raw, v_raw)) = clean.split_once(':') else {
            continue;
        };
        let key = k_raw.trim().trim_matches('"');
        let val = v_raw.trim().trim_matches(',').trim().trim_matches('"');
        if val == "{" || val.is_empty() {
            continue;
        }
        match key {
            "title" => meta.title = val.to_string(),
            "type" => meta.kind = val.to_string(),
            "preview" => meta.preview = val.to_string(),
            "file" => meta.file = val.to_string(),
            "contentrating" => meta.content_rating = val.to_string(),
            _ => {}
        }
    }
    meta
}

/// Garantiza que la configuración de `waywallen` tenga las políticas térmicas de bajo consumo
/// (`any_window = "none"`, `fullscreen = "none"`, etc., dado que Quickshell controla `Pause`/`Resume`
/// reactivamente por D-Bus con conciencia real de escritorios normales vs `special:*` de Hyprland).
pub fn enforce_waywallen_thermal_policy() -> Result<(), String> {
    let cfg_path = expand_home("~/.config/waywallen/config.toml");
    if !cfg_path.exists() {
        return Ok(());
    }
    let content = fs::read_to_string(&cfg_path)
        .map_err(|e| format!("Error leyendo {}: {e}", cfg_path.display()))?;
    let updated = apply_thermal_overrides(&content);
    if updated != content {
        let was_running = is_waywallen_dbus_ready();
        let prev_id = if was_running {
            query_waywallen_current_id()
        } else {
            None
        };
        if was_running {
            stop_waywallen_engine();
        }
        let fresh = fs::read_to_string(&cfg_path).unwrap_or(content);
        let final_toml = apply_thermal_overrides(&fresh);
        let tmp = PathBuf::from(format!("{}.tmp.{}", cfg_path.display(), std::process::id()));
        fs::write(&tmp, &final_toml)
            .and_then(|()| fs::rename(&tmp, &cfg_path))
            .map_err(|e| format!("Error guardando {}: {e}", cfg_path.display()))?;
        if was_running {
            spawn_waywallen_headless()?;
            if let Some(cur) = prev_id {
                let raw_id = cur.strip_prefix("we:").unwrap_or(&cur);
                if query_waywallen_current_id().as_deref() != Some(cur.as_str()) {
                    let _ = call_waywallen_apply_by_id(raw_id);
                }
            }
        }
    }
    Ok(())
}

pub fn apply_thermal_overrides(toml_text: &str) -> String {
    let mut out = Vec::new();
    for line in toml_text.lines() {
        let trimmed = line.trim();
        if trimmed.starts_with("any_window =") {
            out.push("any_window = \"none\"".to_string());
        } else if trimmed.starts_with("focused =") {
            out.push("focused = \"none\"".to_string());
        } else if trimmed.starts_with("maximized =") {
            out.push("maximized = \"none\"".to_string());
        } else if trimmed.starts_with("fullscreen =") {
            out.push("fullscreen = \"none\"".to_string());
        } else if trimmed.starts_with("session_locked =") {
            out.push("session_locked = \"stop\"".to_string());
        } else if trimmed.starts_with("hide_tray_icon =") {
            out.push("hide_tray_icon = true".to_string());
        } else if trimmed.starts_with("title_patterns =") {
            out.push(
                "title_patterns = [\"^([Pp]icture(-|\\\\s)?[Ii]n(-|\\\\s)?[Pp]icture)(.*)$\"]"
                    .to_string(),
            );
        } else {
            out.push(line.to_string());
        }
    }
    out.join("\n") + "\n"
}

fn is_waywallen_dbus_ready() -> bool {
    Command::new("busctl")
        .args([
            "--user",
            "call",
            DBUS_DEST,
            DBUS_PATH,
            DBUS_IFACE,
            "QueueStatus",
        ])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn spawn_waywallen_headless() -> Result<(), String> {
    use std::os::unix::process::CommandExt;

    let bin = if which_exists("waywallen") {
        "waywallen"
    } else if Path::new("/opt/waywallen-bin/usr/bin/waywallen").exists() {
        "/opt/waywallen-bin/usr/bin/waywallen"
    } else {
        return Err(
            "El motor 'waywallen' no está instalado. Instálalo o usa fondos estáticos.".to_string(),
        );
    };

    Command::new(bin)
        .args(["--no-ui", "--no-tray", "--display-backend", "layer-shell"])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .process_group(0)
        .spawn()
        .map_err(|e| format!("Fallo al iniciar motor headless waywallen: {e}"))?;

    for _ in 0..25 {
        if is_waywallen_dbus_ready() {
            return Ok(());
        }
        thread::sleep(Duration::from_millis(120));
    }

    Ok(())
}

/// Inicia `waywallen` estrictamente como motor headless (`--no-ui --no-tray --display-backend layer-shell`)
/// usando la resolución estándar de `PATH`.
pub fn ensure_waywallen_engine() -> Result<(), String> {
    if !which_exists("waywallen") && !Path::new("/opt/waywallen-bin/usr/bin/waywallen").exists() {
        return Err(
            "El motor 'waywallen' no está instalado. Instálalo o usa fondos estáticos.".to_string(),
        );
    }

    enforce_waywallen_thermal_policy()?;

    if is_waywallen_dbus_ready() {
        return Ok(());
    }

    spawn_waywallen_headless()
}

pub fn stop_waywallen_engine() {
    let _ = Command::new("busctl")
        .args(["--user", "call", DBUS_DEST, DBUS_PATH, DBUS_IFACE, "Quit"])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
    for _ in 0..15 {
        if !is_waywallen_dbus_ready() {
            break;
        }
        thread::sleep(Duration::from_millis(40));
    }
    let _ = Command::new("pkill")
        .args(["-x", "waywallen"])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
    let _ = Command::new("pkill")
        .args(["-x", "waywallen-layer-shell"])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
    for _ in 0..10 {
        let alive = Command::new("pgrep")
            .args(["-x", "waywallen"])
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status()
            .map(|s| s.success())
            .unwrap_or(false);
        if !alive {
            break;
        }
        thread::sleep(Duration::from_millis(30));
    }
}

fn apply_static_wallpaper(img_path: &Path) {
    let tool = if which_exists("awww") {
        Some(("awww", "awww-daemon"))
    } else if which_exists("swww") {
        Some(("swww", "swww-daemon"))
    } else {
        None
    };

    let Some((cli, daemon)) = tool else {
        return;
    };

    let is_running = Command::new("pgrep")
        .args(["-x", daemon])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false);

    if !is_running && which_exists(daemon) {
        let _ = Command::new(daemon)
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn();
        thread::sleep(Duration::from_millis(220));
    }

    let _ = Command::new(cli)
        .args([
            "img",
            &img_path.to_string_lossy(),
            "--transition-type",
            "fade",
            "--transition-fps",
            "60",
        ])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
}

fn apply_static_asset_and_palette_opts(
    repo_root: &Path,
    asset_path: &Path,
    wallpaper_id: &str,
    persist_conf: bool,
    reload_quickshell: bool,
) -> String {
    if let Some(raster_path) = resolve_svg_or_raster_target(asset_path) {
        apply_static_wallpaper(&raster_path);
        sync_matugen_and_nimbo_config_opts(
            repo_root,
            Some(&raster_path),
            wallpaper_id,
            persist_conf,
            reload_quickshell,
        )
    } else {
        sync_matugen_and_nimbo_config_opts(
            repo_root,
            None,
            wallpaper_id,
            persist_conf,
            reload_quickshell,
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct WallpaperApplyOutcome {
    pub id: String,
    pub backend: String,
    pub configured_wallpaper: String,
    pub reloaded: bool,
    pub accent: String,
    pub message: String,
}

impl WallpaperApplyOutcome {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"ok\":true,\"id\":\"{}\",\"backend\":\"{}\",\"configured_wallpaper\":\"{}\",\"reloaded\":{},\"accent\":\"{}\",\"message\":\"{}\"}}",
            json_escape(&self.id),
            json_escape(&self.backend),
            json_escape(&self.configured_wallpaper),
            self.reloaded,
            json_escape(&self.accent),
            json_escape(&self.message),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct WallpaperStatus {
    pub waywallen_installed: bool,
    pub daemon_running: bool,
    pub current_id: String,
    pub configured_wallpaper: String,
    pub any_window_policy: String,
    pub fps: u32,
    pub manual_muted: bool,
    pub workshop_count: usize,
    pub static_count: usize,
}

impl WallpaperStatus {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"waywallen_installed\":{},\"daemon_running\":{},\"current_id\":\"{}\",\"configured_wallpaper\":\"{}\",\"any_window_policy\":\"{}\",\"fps\":{},\"manual_muted\":{},\"workshop_count\":{},\"static_count\":{}}}",
            self.waywallen_installed,
            self.daemon_running,
            json_escape(&self.current_id),
            json_escape(&self.configured_wallpaper),
            json_escape(&self.any_window_policy),
            self.fps,
            self.manual_muted,
            self.workshop_count,
            self.static_count,
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct WallpaperControlOutcome {
    pub action: String,
    pub value: Option<String>,
    pub daemon_running: bool,
    pub workshop_count: Option<usize>,
    pub message: String,
}

impl WallpaperControlOutcome {
    pub fn to_json(&self) -> String {
        let val_json = self
            .value
            .as_ref()
            .map(|v| format!("\"{}\"", json_escape(v)))
            .unwrap_or_else(|| "null".to_string());
        let ws_json = self
            .workshop_count
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".to_string());
        format!(
            "{{\"ok\":true,\"action\":\"{}\",\"value\":{},\"daemon_running\":{},\"workshop_count\":{},\"message\":\"{}\"}}",
            json_escape(&self.action),
            val_json,
            self.daemon_running,
            ws_json,
            json_escape(&self.message),
        )
    }
}

fn is_waywallen_installed() -> bool {
    which_exists("waywallen") || Path::new("/opt/waywallen-bin/usr/bin/waywallen").exists()
}

/// Extrae el token numérico seguro (ID interno o `external_id` de Steam Workshop `431960`)
/// desde entradas como `"we:3800447931"`, `"3800447931"` o `".../431960/3800447931/scene.pkg"`.
pub fn extract_numeric_we_token(raw: &str) -> Option<String> {
    let trimmed = raw.trim();
    let stripped = trimmed.strip_prefix("we:").unwrap_or(trimmed);
    if !stripped.is_empty() && stripped.chars().all(|c| c.is_ascii_digit()) {
        return Some(stripped.to_string());
    }
    let parts: Vec<&str> = stripped.split('/').collect();
    for win in parts.windows(2) {
        if win[0] == "431960" && !win[1].is_empty() && win[1].chars().all(|c| c.is_ascii_digit()) {
            return Some(win[1].to_string());
        }
    }
    None
}

/// Resuelve el `item.id` entero interno de `waywallen-v2.db` a partir de un ID directo o de un
/// `external_id` de Steam Workshop (`431960`), priorizando coincidencia exacta sobre `item.id`.
pub fn query_waywallen_db_id(db_path: &Path, candidate: &str) -> Option<String> {
    if !db_path.exists() || !which_exists("sqlite3") {
        return None;
    }
    let digits = extract_numeric_we_token(candidate)?;
    let sql = format!(
        "SELECT CAST(id AS TEXT) FROM item \
         WHERE hidden = 0 AND (CAST(id AS TEXT) = '{digits}' OR external_id = '{digits}' OR path LIKE '%/{digits}/%') \
         ORDER BY (CAST(id AS TEXT) = '{digits}') DESC, id ASC LIMIT 1;"
    );
    let out = Command::new("sqlite3")
        .args([
            "-init",
            "/dev/null",
            "-batch",
            "-noheader",
            "-list",
            &db_path.to_string_lossy(),
            &sql,
        ])
        .stderr(Stdio::null())
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    let line = String::from_utf8_lossy(&out.stdout)
        .lines()
        .map(str::trim)
        .find(|s| !s.is_empty() && s.chars().all(|c| c.is_ascii_digit()))?
        .to_string();
    Some(line)
}

fn call_waywallen_dbus_rescan() -> bool {
    Command::new("busctl")
        .args(["--user", "call", DBUS_DEST, DBUS_PATH, DBUS_IFACE, "Rescan"])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn call_waywallen_apply_by_id(raw_db_id: &str) -> bool {
    Command::new("busctl")
        .args([
            "--user",
            "call",
            DBUS_DEST,
            DBUS_PATH,
            DBUS_IFACE,
            "ApplyById",
            "s",
            raw_db_id,
        ])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn call_waywallen_apply_via_portal(asset_path: &Path) -> bool {
    if !asset_path.is_file() {
        return false;
    }
    let uri = format!("file://{}", asset_path.to_string_lossy());
    Command::new("busctl")
        .args([
            "--user",
            "call",
            DBUS_DEST,
            DBUS_PATH,
            DBUS_IFACE,
            "ApplyViaPortal",
            "s",
            &uri,
        ])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn resolve_or_rescan_waywallen_db_id(
    db_path: &Path,
    primary_candidate: &str,
    workshop_candidate: &str,
) -> Option<String> {
    if let Some(id) = query_waywallen_db_id(db_path, primary_candidate) {
        return Some(id);
    }
    if !workshop_candidate.is_empty()
        && workshop_candidate != primary_candidate
        && let Some(id) = query_waywallen_db_id(db_path, workshop_candidate)
    {
        return Some(id);
    }

    // Si es un ítem recién suscrito en Steam Workshop aún no indexado en waywallen-v2.db:
    // disparar D-Bus Rescan y reconsultar con backoff breve.
    if call_waywallen_dbus_rescan() {
        for _ in 0..15 {
            thread::sleep(Duration::from_millis(200));
            if let Some(id) = query_waywallen_db_id(db_path, primary_candidate) {
                return Some(id);
            }
            if !workshop_candidate.is_empty()
                && let Some(id) = query_waywallen_db_id(db_path, workshop_candidate)
            {
                return Some(id);
            }
        }
    }
    None
}

pub fn apply_wallpaper_opts(
    repo_root: &Path,
    target_id_or_path: &str,
    reload_quickshell: bool,
) -> Result<WallpaperApplyOutcome, String> {
    apply_wallpaper_internal(repo_root, target_id_or_path, true, reload_quickshell)
}

fn apply_wallpaper_internal(
    repo_root: &Path,
    target_id_or_path: &str,
    persist_conf: bool,
    reload_quickshell: bool,
) -> Result<WallpaperApplyOutcome, String> {
    let db_path = expand_home("~/.local/share/waywallen/waywallen-v2.db");
    let catalog = discover_wallpapers(repo_root);
    let clean_target = target_id_or_path
        .strip_prefix("we:")
        .unwrap_or(target_id_or_path);

    let found = catalog.iter().find(|w| {
        w.id == target_id_or_path
            || w.id.strip_prefix("we:") == Some(clean_target)
            || (!w.workshop_id.is_empty() && w.workshop_id == clean_target)
            || w.asset_path.to_string_lossy() == target_id_or_path
            || w.preview_path.to_string_lossy() == target_id_or_path
    });

    if let Some(entry) = found {
        match entry.backend {
            WallpaperBackend::WallpaperEngine => {
                ensure_waywallen_engine()?;
                let raw_entry_id = entry.id.strip_prefix("we:").unwrap_or(&entry.id);
                let mut resolved_db_id = resolve_or_rescan_waywallen_db_id(
                    &db_path,
                    raw_entry_id,
                    &entry.workshop_id,
                )
                .unwrap_or_else(|| raw_entry_id.to_string());

                let mut applied_ok = call_waywallen_apply_by_id(&resolved_db_id);
                if !applied_ok {
                    // Reintentar forzando Rescan por si la entrada cambió de ID tras reindexar Workshop
                    if call_waywallen_dbus_rescan() {
                        for _ in 0..10 {
                            thread::sleep(Duration::from_millis(200));
                            if let Some(fresh_id) =
                                query_waywallen_db_id(&db_path, &entry.workshop_id)
                                    .or_else(|| query_waywallen_db_id(&db_path, clean_target))
                            {
                                resolved_db_id = fresh_id;
                                break;
                            }
                        }
                        applied_ok = call_waywallen_apply_by_id(&resolved_db_id);
                    }
                    if !applied_ok {
                        applied_ok = call_waywallen_apply_via_portal(&entry.asset_path);
                    }
                }

                if !applied_ok {
                    return Err(format!(
                        "waywallen D-Bus rechazó aplicar ID '{}' (target '{}')",
                        resolved_db_id, target_id_or_path
                    ));
                }

                let canonical_id = format!("we:{resolved_db_id}");
                let raster_prev = resolve_svg_or_raster_target(&entry.preview_path);
                let accent = sync_matugen_and_nimbo_config_opts(
                    repo_root,
                    raster_prev.as_deref(),
                    &canonical_id,
                    persist_conf,
                    reload_quickshell,
                );
                let msg = format!(
                    "Aplicado en motor headless Waywallen: {} ({})",
                    entry.title, canonical_id
                );
                Ok(WallpaperApplyOutcome {
                    id: canonical_id.clone(),
                    backend: "waywallen".to_string(),
                    configured_wallpaper: canonical_id,
                    reloaded: reload_quickshell,
                    accent,
                    message: msg,
                })
            }
            WallpaperBackend::StaticImage => {
                stop_waywallen_engine();
                let accent = apply_static_asset_and_palette_opts(
                    repo_root,
                    &entry.asset_path,
                    &entry.id,
                    persist_conf,
                    reload_quickshell,
                );
                let msg = format!(
                    "Aplicado fondo estático: {} ({})",
                    entry.title,
                    entry.asset_path.display()
                );
                Ok(WallpaperApplyOutcome {
                    id: entry.id.clone(),
                    backend: "static".to_string(),
                    configured_wallpaper: entry.id.clone(),
                    reloaded: reload_quickshell,
                    accent,
                    message: msg,
                })
            }
        }
    } else if target_id_or_path.starts_with("we:")
        || (!clean_target.is_empty() && clean_target.chars().all(|c| c.is_ascii_digit()))
    {
        // Caso directo we:<workshop_id> recién suscrito cuya carpeta aún se estaba poblando al descubrir:
        ensure_waywallen_engine()?;
        let Some(resolved_db_id) =
            resolve_or_rescan_waywallen_db_id(&db_path, clean_target, clean_target)
        else {
            return Err(format!(
                "No se encontró el item de Wallpaper Engine '{target_id_or_path}' ni siquiera tras ejecutar Rescan."
            ));
        };
        if !call_waywallen_apply_by_id(&resolved_db_id) {
            return Err(format!(
                "waywallen D-Bus rechazó aplicar ID resuelto '{resolved_db_id}'"
            ));
        }
        let canonical_id = format!("we:{resolved_db_id}");
        let refreshed = discover_wallpapers(repo_root);
        let prev = refreshed
            .iter()
            .find(|w| w.id == canonical_id)
            .and_then(|w| resolve_svg_or_raster_target(&w.preview_path));
        let accent = sync_matugen_and_nimbo_config_opts(
            repo_root,
            prev.as_deref(),
            &canonical_id,
            persist_conf,
            reload_quickshell,
        );
        let msg = format!("Aplicado en motor headless Waywallen ({canonical_id})");
        Ok(WallpaperApplyOutcome {
            id: canonical_id.clone(),
            backend: "waywallen".to_string(),
            configured_wallpaper: canonical_id,
            reloaded: reload_quickshell,
            accent,
            message: msg,
        })
    } else {
        let p = expand_home(target_id_or_path);
        let resolved_p = if p.exists() {
            p
        } else if repo_root.join("dots/wallpapers").join(target_id_or_path).exists() {
            repo_root.join("dots/wallpapers").join(target_id_or_path)
        } else {
            return Err(format!(
                "No se encontró el wallpaper '{target_id_or_path}' en el catálogo."
            ));
        };
        stop_waywallen_engine();
        let wall_ref = resolved_p
            .file_name()
            .and_then(|n| n.to_str())
            .unwrap_or(target_id_or_path)
            .to_string();
        let accent = apply_static_asset_and_palette_opts(
            repo_root,
            &resolved_p,
            &wall_ref,
            persist_conf,
            reload_quickshell,
        );
        let msg = format!("Aplicada imagen directa: {}", resolved_p.display());
        Ok(WallpaperApplyOutcome {
            id: wall_ref.clone(),
            backend: "static".to_string(),
            configured_wallpaper: wall_ref,
            reloaded: reload_quickshell,
            accent,
            message: msg,
        })
    }
}

/// Restaura en inicio de sesión el fondo configurado en las 3 capas (`nimbo.conf` / `defaults.conf`)
/// sin disparar `quickshell ipc ... reloadConfig` ni sobrescribir innecesariamente `nimbo.conf`.
pub fn restore_wallpaper(repo_root: &Path) -> Result<WallpaperApplyOutcome, String> {
    let cfg = theme::load_nimbo_config(repo_root);
    let configured = if cfg.wallpaper.trim().is_empty() {
        "static:tinta".to_string()
    } else {
        cfg.wallpaper.trim().to_string()
    };

    match apply_wallpaper_internal(repo_root, &configured, false, false) {
        Ok(mut out) => {
            out.configured_wallpaper = configured;
            Ok(out)
        }
        Err(primary_err) if configured != "static:tinta" => {
            let mut fallback =
                apply_wallpaper_internal(repo_root, "static:tinta", false, false)
                    .map_err(|_| primary_err)?;
            fallback.configured_wallpaper = configured;
            Ok(fallback)
        }
        Err(e) => Err(e),
    }
}

pub fn parse_waywallen_config_policy(toml_text: &str) -> (String, u32, bool) {
    let mut any_window = String::from("none");
    let mut fps = 30u32;
    let mut manual_muted = false;

    for line in toml_text.lines() {
        let trimmed = line.trim();
        if trimmed.starts_with('#') || trimmed.is_empty() {
            continue;
        }
        if let Some((k, v)) = trimmed.split_once('=') {
            let key = k.trim();
            let val = v.trim().trim_matches('"').trim_matches('\'');
            match key {
                "any_window" => any_window = val.to_string(),
                "fps" => {
                    if let Ok(parsed_fps) = val.parse::<u32>()
                        && parsed_fps > 0
                    {
                        fps = parsed_fps;
                    }
                }
                "manual_muted" => manual_muted = val == "true",
                _ => {}
            }
        }
    }

    (any_window, fps, manual_muted)
}

pub fn apply_waywallen_fps_override(toml_text: &str, fps: u32) -> String {
    let mut out = Vec::new();
    let mut saw_fps = false;
    for line in toml_text.lines() {
        let trimmed = line.trim();
        if !trimmed.starts_with('#')
            && let Some((k, _)) = trimmed.split_once('=')
            && k.trim() == "fps"
        {
            out.push(format!("fps = \"{fps}\""));
            saw_fps = true;
        } else {
            out.push(line.to_string());
        }
    }
    if !saw_fps {
        if !out.is_empty() {
            out.push(String::new());
        }
        for sec in [
            "plugin.waywallen-image",
            "plugin.waywallen-video",
            "plugin.wescene-renderer",
            "plugin.weweb-renderer",
        ] {
            out.push(format!("[{sec}]"));
            out.push(format!("fps = \"{fps}\""));
            out.push(String::new());
        }
    }
    out.join("\n") + "\n"
}

pub fn get_wallpaper_status(repo_root: &Path) -> WallpaperStatus {
    let waywallen_installed = is_waywallen_installed();
    let daemon_running = is_waywallen_dbus_ready();
    let cfg = theme::load_nimbo_config(repo_root);
    let configured_wallpaper = cfg.wallpaper;

    let current_id = if daemon_running {
        query_waywallen_current_id().unwrap_or_else(|| configured_wallpaper.clone())
    } else {
        configured_wallpaper.clone()
    };

    let ww_cfg_path = expand_home("~/.config/waywallen/config.toml");
    let (any_window_policy, fps, manual_muted) = fs::read_to_string(&ww_cfg_path)
        .map(|raw| parse_waywallen_config_policy(&raw))
        .unwrap_or_else(|_| ("unconfigured".to_string(), 30, false));

    let entries = discover_wallpapers(repo_root);
    let workshop_count = entries
        .iter()
        .filter(|e| e.backend == WallpaperBackend::WallpaperEngine)
        .count();
    let static_count = entries
        .iter()
        .filter(|e| e.backend == WallpaperBackend::StaticImage)
        .count();

    WallpaperStatus {
        waywallen_installed,
        daemon_running,
        current_id,
        configured_wallpaper,
        any_window_policy,
        fps,
        manual_muted,
        workshop_count,
        static_count,
    }
}

pub fn control_wallpaper(
    repo_root: &Path,
    action: &str,
    value: Option<&str>,
) -> Result<WallpaperControlOutcome, String> {
    let norm = action.trim().to_ascii_lowercase();
    match norm.as_str() {
        "pause" | "resume" | "mute" | "unmute" => {
            let _ = enforce_waywallen_thermal_policy();
            let dbus_method = match norm.as_str() {
                "pause" => "Pause",
                "resume" => "Resume",
                "mute" => "Mute",
                _ => "Unmute",
            };
            let running = is_waywallen_dbus_ready();
            if !running {
                return Ok(WallpaperControlOutcome {
                    action: norm.clone(),
                    value: None,
                    daemon_running: false,
                    workshop_count: None,
                    message: format!(
                        "waywallen inactivo (fondo estático); '{norm}' registrado sin acción D-Bus"
                    ),
                });
            }
            let ok = Command::new("busctl")
                .args([
                    "--user",
                    "call",
                    DBUS_DEST,
                    DBUS_PATH,
                    DBUS_IFACE,
                    dbus_method,
                ])
                .stdout(Stdio::null())
                .stderr(Stdio::null())
                .status()
                .map(|s| s.success())
                .unwrap_or(false);
            if !ok {
                return Err(format!("Fallo invocando D-Bus Daemon1.{dbus_method}"));
            }
            Ok(WallpaperControlOutcome {
                action: norm,
                value: None,
                daemon_running: true,
                workshop_count: None,
                message: format!("waywallen D-Bus Daemon1.{dbus_method} aplicado"),
            })
        }
        "rescan" => {
            if is_waywallen_installed() {
                ensure_waywallen_engine()?;
                if !call_waywallen_dbus_rescan() {
                    return Err("Fallo invocando D-Bus Daemon1.Rescan".to_string());
                }
                // Dar margen breve a waywallen para indexar novedades de Workshop en waywallen-v2.db
                thread::sleep(Duration::from_millis(650));
            }
            let entries = discover_wallpapers(repo_root);
            let ws_count = entries
                .iter()
                .filter(|e| e.backend == WallpaperBackend::WallpaperEngine)
                .count();
            let running = is_waywallen_dbus_ready();
            Ok(WallpaperControlOutcome {
                action: "rescan".to_string(),
                value: None,
                daemon_running: running,
                workshop_count: Some(ws_count),
                message: format!(
                    "Catálogo Steam Workshop / Waywallen reescaneado ({ws_count} items WE)"
                ),
            })
        }
        "fps" => {
            let Some(raw_fps) = value else {
                return Err("Uso: nimbo wallpaper control fps <10..240> [--json]".to_string());
            };
            let fps: u32 = raw_fps.trim().parse().map_err(|_| {
                format!("Valor de FPS inválido '{raw_fps}' (esperado entero 10..=240)")
            })?;
            if !(10..=240).contains(&fps) {
                return Err(format!("FPS {fps} fuera de rango permitido (10..=240)"));
            }

            let cfg_path = expand_home("~/.config/waywallen/config.toml");
            if let Some(parent) = cfg_path.parent() {
                fs::create_dir_all(parent)
                    .map_err(|e| format!("Error creando {}: {e}", parent.display()))?;
            }
            let running = is_waywallen_dbus_ready();
            let prev_id = if running {
                query_waywallen_current_id()
            } else {
                None
            };
            if running {
                stop_waywallen_engine();
            }
            let existing = fs::read_to_string(&cfg_path).unwrap_or_default();
            let updated = apply_thermal_overrides(&apply_waywallen_fps_override(&existing, fps));
            let tmp = PathBuf::from(format!("{}.tmp.{}", cfg_path.display(), std::process::id()));
            fs::write(&tmp, &updated)
                .and_then(|()| fs::rename(&tmp, &cfg_path))
                .map_err(|e| format!("Error actualizando {}: {e}", cfg_path.display()))?;

            if running {
                spawn_waywallen_headless()?;
                if let Some(cur) = prev_id {
                    let raw_id = cur.strip_prefix("we:").unwrap_or(&cur);
                    if query_waywallen_current_id().as_deref() != Some(cur.as_str()) {
                        let _ = call_waywallen_apply_by_id(raw_id);
                    }
                }
            }
            let now_running = is_waywallen_dbus_ready();
            Ok(WallpaperControlOutcome {
                action: "fps".to_string(),
                value: Some(fps.to_string()),
                daemon_running: now_running,
                workshop_count: None,
                message: format!("FPS de plugins Waywallen actualizado a {fps}"),
            })
        }
        other => Err(format!(
            "Acción de control desconocida '{other}'. Usa pause, resume, mute, unmute, rescan o fps <valor>."
        )),
    }
}

fn sync_matugen_and_nimbo_config_opts(
    repo_root: &Path,
    raster_img: Option<&Path>,
    wallpaper_ref: &str,
    persist_conf: bool,
    reload_quickshell: bool,
) -> String {
    let mut cfg = theme::load_nimbo_config(repo_root);
    let cfg_is_dark = cfg.theme != "light";
    let dynamic_on = cfg.dynamic_colors;

    if !dynamic_on {
        if persist_conf && theme::has_writable_or_present_config(repo_root) {
            cfg.wallpaper = wallpaper_ref.to_string();
            let _ = theme::save_nimbo_config_opts(repo_root, &cfg, reload_quickshell);
        }
        let sat_pal = palette_for_config(repo_root);
        let _ = sync_satellite_apps_for_config(repo_root);
        sync_hyprland_borders_for_palette(&sat_pal);
        return sat_pal.accent_hex;
    }

    let mut resolved_accent: Option<String> = None;
    let mut extracted_pal: Option<WallpaperPalette> = None;

    if let Some(img_path) = raster_img {
        if img_path.is_file() {
            // Extraer paleta nativa en Rust y sincronizar colores de Neovim en $XDG_STATE_HOME/nimbo/matugen_colors.lua
            let cache_path = palette_cache_path();
            if let Ok(pal) = extract_wallpaper_palette_with_cache(
                repo_root,
                &img_path.to_string_lossy(),
                &cache_path,
            ) {
                resolved_accent = Some(pal.accent_hex.clone());
                extracted_pal = Some(pal);
            }

            if which_exists("matugen") {
                let ran_ok = Command::new("matugen")
                    .args([
                        "image",
                        &img_path.to_string_lossy(),
                        "--source-color-index",
                        "0",
                    ])
                    .stdout(Stdio::null())
                    .stderr(Stdio::null())
                    .status()
                    .map(|s| s.success())
                    .unwrap_or(false);

                if ran_ok {
                    let override_candidates = [
                        xdg_state_nimbo_dir().join("accent-override.json"),
                        expand_home("~/.config/nimbo/accent-override.json"),
                    ];
                    for ov_path in &override_candidates {
                        if let Ok(raw) = fs::read_to_string(ov_path)
                            && let Some(acc) = parse_accent_override_json(&raw)
                        {
                            resolved_accent = Some(acc);
                            break;
                        }
                    }
                }
            }
        }
    } else {
        let fallback_pal = WallpaperPalette {
            accent_hex: STATIC_DEFAULT_ACCENT.to_string(),
            ..Default::default()
        };
        extracted_pal = Some(fallback_pal);
        resolved_accent = Some(STATIC_DEFAULT_ACCENT.to_string());
    }

    if persist_conf && theme::has_writable_or_present_config(repo_root) {
        cfg.wallpaper = wallpaper_ref.to_string();
        if raster_img.is_none() {
            cfg.accent = STATIC_DEFAULT_ACCENT.to_string();
        } else if let Some(ref acc) = resolved_accent {
            cfg.accent = acc.clone();
        }
        let _ = theme::save_nimbo_config_opts(repo_root, &cfg, reload_quickshell);
    }

    let eff_accent = resolved_accent.clone().unwrap_or_else(|| cfg.accent.clone());
    let mut sat_pal = extracted_pal.unwrap_or_else(|| palette_from_accent_hex(&eff_accent, cfg_is_dark));
    sat_pal.is_dark = cfg_is_dark;
    sat_pal.accent_hex = eff_accent.clone();
    write_nvim_state_colors(&sat_pal);
    let _ = sync_satellite_apps_from_palette(&sat_pal);
    #[cfg(not(test))]
    {
        let _ = crate::greeter::sync_greeter_with_palette(repo_root, &sat_pal, &cfg);
    }
    sync_hyprland_borders_for_palette(&sat_pal);

    eff_accent
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::SystemTime;

    fn make_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let dir = std::env::temp_dir().join(format!(
            "nimbo-wall-test-{label}-{}-{nanos}",
            std::process::id()
        ));
        fs::create_dir_all(&dir).expect("create temp dir");
        dir
    }

    #[test]
    fn test_parse_project_json() {
        let sample = r#"{
            "contentrating" : "Mature",
            "file" : "scene.json",
            "general" : {
                "properties" : {
                    "schemecolor" : {
                        "type" : "color"
                    }
                }
            },
            "preview" : "preview.jpg",
            "tags" : ["Anime", "Pixel art"],
            "title" : "Sonic vs Shadow RGB",
            "type" : "scene"
        }"#;
        let meta = parse_project_json(sample);
        assert_eq!(meta.title, "Sonic vs Shadow RGB");
        assert_eq!(meta.kind, "scene");
        assert_eq!(meta.preview, "preview.jpg");
        assert_eq!(meta.file, "scene.json");
        assert_eq!(meta.content_rating, "Mature");
        assert_eq!(meta.tags, vec!["Anime", "Pixel art"]);
    }

    #[test]
    fn test_apply_thermal_overrides_sets_any_window_none() {
        let input = "any_window = \"pause\"\nfocused = \"pause\"\nmaximized = \"pause\"\nfullscreen = \"pause\"\nhide_tray_icon = false\ntitle_patterns = []\n";
        let out = apply_thermal_overrides(input);
        assert!(out.contains("any_window = \"none\""));
        assert!(out.contains("focused = \"none\""));
        assert!(out.contains("maximized = \"none\""));
        assert!(out.contains("fullscreen = \"none\""));
        assert!(out.contains("hide_tray_icon = true"));
        assert!(out.contains(
            "title_patterns = [\"^([Pp]icture(-|\\\\s)?[Ii]n(-|\\\\s)?[Pp]icture)(.*)$\"]"
        ));
    }

    #[test]
    fn test_svg_companion_resolution_and_deduplication() {
        let dir = make_temp_dir("svg-companion");
        let walls_dir = dir.join("dots/wallpapers");
        fs::create_dir_all(&walls_dir).unwrap();

        let svg_solo = walls_dir.join("solo_vec.svg");
        fs::write(&svg_solo, "<svg></svg>").unwrap();
        assert_eq!(resolve_svg_or_raster_target(&svg_solo), None);

        let svg_paired = walls_dir.join("paired_vec.svg");
        let png_paired = walls_dir.join("paired_vec.png");
        fs::write(&svg_paired, "<svg></svg>").unwrap();
        fs::write(&png_paired, b"\x89PNG\r\n\x1a\n").unwrap();
        assert_eq!(
            resolve_svg_or_raster_target(&svg_paired),
            Some(png_paired.clone())
        );

        let mut static_entries = Vec::new();
        discover_static_wallpapers_into(&[walls_dir], &mut static_entries);
        assert_eq!(
            static_entries
                .iter()
                .filter(|w| w.id == "static:paired_vec")
                .count(),
            1
        );
        let paired_entry = static_entries
            .iter()
            .find(|w| w.id == "static:paired_vec")
            .expect("paired_vec discovered");
        assert_eq!(paired_entry.preview_path, png_paired);
        assert_eq!(paired_entry.asset_path, png_paired);

        let override_json = "{\n  \"accent\": \"#b9c3ff\",\n  \"accent_soft\": \"#384379\"\n}\n";
        assert_eq!(
            parse_accent_override_json(override_json).as_deref(),
            Some("#B9C3FF")
        );

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn test_ppm_p6_parser_and_hsv_palette_math() {
        // Cabecera P6 con comentario intermedio y 4 píxeles (3 oscuros índigo + 1 carmesí vibrante)
        let mut ppm = b"P6\n# generated by nimbo test\n2 2\n255\n".to_vec();
        ppm.extend_from_slice(&[
            18, 20, 28, // dark base
            18, 20, 28, // dark base
            20, 22, 30, // dark base
            245, 46, 62, // vibrant crimson #F52E3E
        ]);

        let (w, h, rgb) = parse_ppm_p6(&ppm).expect("valid P6 PPM");
        assert_eq!((w, h), (2, 2));
        assert_eq!(rgb.len(), 12);

        let pal = extract_palette_from_rgb(&rgb);
        assert!(pal.is_dark);
        assert!(pal.primary_hex.starts_with('#') && pal.primary_hex.len() == 7);
        assert!(pal.accent_hex.starts_with('#') && pal.accent_hex.len() == 7);
        assert_ne!(pal.accent_hex, pal.primary_hex);

        // Validar serialización y deserialización JSON exacta de NimboTheme.qml
        let json_str = pal.to_json();
        let val = parse_json(&json_str).expect("valid palette JSON");
        let roundtrip = WallpaperPalette::from_json_value(&val).expect("palette roundtrip");
        assert_eq!(roundtrip, pal);

        // Validar rampa clara cuando la imagen dominante es luminosa
        let mut light_rgb = Vec::new();
        for _ in 0..12 {
            light_rgb.extend_from_slice(&[242, 240, 235]);
        }
        for _ in 0..4 {
            light_rgb.extend_from_slice(&[40, 120, 230]);
        }
        let light_pal = extract_palette_from_rgb(&light_rgb);
        assert!(!light_pal.is_dark);
        assert_eq!(light_pal.primary_hex, light_pal.light.base);

        // Validar Lua de Neovim
        let lua = pal.to_nvim_lua();
        assert!(lua.contains("crust"));
        assert!(lua.contains("rosewater"));

        // Validar generadores satélite y escritura en state/config de prueba
        let kitty = pal.to_kitty_conf();
        assert!(kitty.contains("foreground #"));
        assert!(kitty.contains("active_tab_background #"));

        let btop = pal.to_btop_theme();
        assert!(btop.contains("theme[main_bg]=\"#"));
        assert!(btop.contains("theme[hi_fg]=\"#"));

        let vesktop = pal.to_vesktop_css();
        assert!(vesktop.contains("--nimbo-accent:"));
        assert!(vesktop.contains("--background-primary:"));

        let spice = pal.to_spicetify_ini();
        assert!(spice.contains("[nimbo]"));
        assert!(!spice.contains('#'));

        let tmp_state = make_temp_dir("sat-state");
        let tmp_cfg = make_temp_dir("sat-cfg");
        fs::create_dir_all(tmp_cfg.join("btop/themes")).unwrap();
        fs::create_dir_all(tmp_cfg.join("vesktop/themes")).unwrap();
        fs::create_dir_all(tmp_cfg.join("spicetify/Themes")).unwrap();

        let light_pal = palette_from_accent_hex("#3584E4", false);
        let written = sync_satellite_apps_in(&tmp_state, &tmp_cfg, &light_pal, false);
        assert!(written.iter().any(|p| p.ends_with("kitty-colors.conf")));
        assert!(written.iter().any(|p| p.ends_with("btop-nimbo.theme")));
        assert!(written.iter().any(|p| p.ends_with("themes/nimbo.theme")));
        assert!(written.iter().any(|p| p.ends_with("nimbo-dynamic.theme.css")));
        assert!(written.iter().any(|p| p.ends_with("nimbo/color.ini")));
        assert!(written.iter().any(|p| p.ends_with("gtk-colors.css")));

        let gtk_css = fs::read_to_string(tmp_state.join("gtk-colors.css")).unwrap();
        assert!(gtk_css.contains("@define-color accent_color #3584E4;"));
        assert!(gtk_css.contains(&format!(
            "@define-color window_bg_color {};",
            light_pal.light.base
        )));

        let _ = fs::remove_dir_all(&tmp_state);
        let _ = fs::remove_dir_all(&tmp_cfg);
    }

    #[test]
    fn test_curated_schemes_catalog_gtk_css_and_config_precedence() {
        let schemes = list_curated_schemes();
        assert_eq!(schemes.len(), 11);

        let expected_ids = [
            "nimbo-tinta",
            "nimbo-oro",
            "catppuccin",
            "tokyonight",
            "rose-pine",
            "gruvbox",
            "nord",
            "dracula",
            "everforest",
            "kanagawa",
            "solarized",
        ];
        for id in expected_ids {
            let pal = palette_for_scheme(id).unwrap_or_else(|| panic!("missing scheme {id}"));
            assert!(parse_hex_rgb(&pal.primary_hex).is_some(), "bad primary {id}");
            assert!(parse_hex_rgb(&pal.accent_hex).is_some(), "bad accent {id}");
            for hex in [
                &pal.dark.base,
                &pal.dark.bar,
                &pal.dark.card,
                &pal.dark.elevated,
                &pal.dark.muted,
                &pal.dark.border,
                &pal.dark.accent_soft,
                &pal.light.base,
                &pal.light.bar,
                &pal.light.card,
                &pal.light.elevated,
                &pal.light.muted,
                &pal.light.border,
                &pal.light.accent_soft,
            ] {
                assert!(parse_hex_rgb(hex).is_some(), "bad hex {hex} in {id}");
            }
            let css_dark = pal.to_gtk_css(true);
            assert!(css_dark.contains(&format!("@define-color accent_color {};", pal.accent_hex)));
            assert!(css_dark.contains(&format!("@define-color window_bg_color {};", pal.dark.base)));

            let css_light = pal.to_gtk_css(false);
            assert!(css_light.contains(&format!("@define-color window_bg_color {};", pal.light.base)));
        }
        assert!(palette_for_scheme("non-existent").is_none());

        // Probar JSON de CuratedSchemeSpec
        let cat_spec = find_curated_scheme("CATPPUCCIN").unwrap();
        let cat_json = cat_spec.to_json();
        let parsed = parse_json(&cat_json).expect("valid scheme json");
        assert_eq!(parsed.get("id").and_then(JsonValue::as_str), Some("catppuccin"));
        assert_eq!(
            parsed.get("accent").and_then(JsonValue::as_str),
            Some("#CBA6F7")
        );

        // Precedencia de configuración:
        // 1) dynamic_colors = false, color_scheme = catppuccin -> gana Catppuccin (#CBA6F7) sobre accent = #DBAE63
        let root = make_temp_dir("scheme-precedence");
        let nimbo_dir = root.join("dots/nimbo");
        let state_dir = make_temp_dir("scheme-state");
        let cfg_dir = make_temp_dir("scheme-cfg");
        fs::create_dir_all(&nimbo_dir).unwrap();

        fs::write(
            nimbo_dir.join("nimbo.conf"),
            "appearance {\n    theme = dark\n    dynamic_colors = false\n    color_scheme = catppuccin\n    accent = #DBAE63\n    window_radius = 16\n    wallpaper = static:tinta\n}\n\nbar {\n    position = bottom\n    behavior = always\n}\n",
        )
        .unwrap();

        let written = sync_satellite_apps_for_config_in(&root, &state_dir, &cfg_dir, false);
        assert!(written.iter().any(|p| p.ends_with("matugen_colors.lua")));
        assert!(written.iter().any(|p| p.ends_with("gtk-colors.css")));
        assert!(written.iter().any(|p| p.ends_with("kitty-colors.conf")));

        let nvim_lua = fs::read_to_string(state_dir.join("matugen_colors.lua")).unwrap();
        assert!(nvim_lua.contains("base      = \"#181825\""));
        assert!(nvim_lua.contains("rosewater = \"#cba6f7\""));

        let gtk_dark = fs::read_to_string(state_dir.join("gtk-colors.css")).unwrap();
        assert!(gtk_dark.contains("@define-color accent_color #CBA6F7;"));
        assert!(gtk_dark.contains("@define-color window_bg_color #181825;"));
        assert!(gtk_dark.contains("@define-color card_bg_color #26273A;"));

        // 2) theme = light + color_scheme = catppuccin -> usa rampa Latte clara en GTK/Kitty/etc.
        fs::write(
            nimbo_dir.join("nimbo.conf"),
            "appearance {\n    theme = light\n    dynamic_colors = false\n    color_scheme = catppuccin\n    accent = #DBAE63\n}\n\nbar {\n    position = bottom\n    behavior = always\n}\n",
        )
        .unwrap();
        let _ = sync_satellite_apps_for_config_in(&root, &state_dir, &cfg_dir, false);
        let gtk_light = fs::read_to_string(state_dir.join("gtk-colors.css")).unwrap();
        assert!(gtk_light.contains("@define-color window_bg_color #EFF1F5;"));
        assert!(gtk_light.contains("@define-color accent_color #CBA6F7;"));

        // 3) color_scheme = custom -> usa palette_from_accent_hex(#DBAE63)
        fs::write(
            nimbo_dir.join("nimbo.conf"),
            "appearance {\n    theme = dark\n    dynamic_colors = false\n    color_scheme = custom\n    accent = #DBAE63\n}\n\nbar {\n    position = bottom\n    behavior = always\n}\n",
        )
        .unwrap();
        let _ = sync_satellite_apps_for_config_in(&root, &state_dir, &cfg_dir, false);
        let gtk_custom = fs::read_to_string(state_dir.join("gtk-colors.css")).unwrap();
        assert!(gtk_custom.contains("@define-color accent_color #DBAE63;"));

        // 4) dynamic_colors = true tiene prioridad sobre color_scheme = catppuccin
        fs::write(
            nimbo_dir.join("nimbo.conf"),
            "appearance {\n    theme = dark\n    dynamic_colors = true\n    color_scheme = catppuccin\n    accent = #DBAE63\n}\n\nbar {\n    position = bottom\n    behavior = always\n}\n",
        )
        .unwrap();
        let dyn_pal = palette_for_config(&root);
        assert_eq!(dyn_pal.accent_hex, "#DBAE63");

        let _ = fs::remove_dir_all(&root);
        let _ = fs::remove_dir_all(&state_dir);
        let _ = fs::remove_dir_all(&cfg_dir);
    }

    #[test]
    fn test_workshop_to_waywallen_db_id_resolution_and_fps_policy() {
        assert_eq!(
            extract_numeric_we_token("we:3800447931").as_deref(),
            Some("3800447931")
        );
        assert_eq!(extract_numeric_we_token("4331").as_deref(), Some("4331"));
        assert_eq!(
            extract_numeric_we_token(
                "/home/user/.steam/steam/steamapps/workshop/content/431960/3800447931/scene.pkg"
            )
            .as_deref(),
            Some("3800447931")
        );
        assert_eq!(extract_numeric_we_token("static:tinta"), None);

        let sample_toml = "[global]\nmanual_muted = true\n[global.auto_replay]\nany_window = \"none\"\n[plugin.wescene-renderer]\nfps = \"30\"\n";
        let (policy, fps, muted) = parse_waywallen_config_policy(sample_toml);
        assert_eq!(policy, "none");
        assert_eq!(fps, 30);
        assert!(muted);

        let updated_fps = apply_waywallen_fps_override(sample_toml, 60);
        assert!(updated_fps.contains("fps = \"60\""));

        if which_exists("sqlite3") {
            let dir = make_temp_dir("sqlite-we-resolve");
            let db_path = dir.join("waywallen-v2.db");
            let init_sql = "\
                CREATE TABLE item (id INTEGER PRIMARY KEY, external_id TEXT, path TEXT, hidden BOOLEAN NOT NULL DEFAULT 0); \
                INSERT INTO item (id, external_id, path, hidden) VALUES \
                  (4331, '3800447931', 'steamapps/workshop/content/431960/3800447931/scene.pkg', 0), \
                  (270, '1085693667', 'steamapps/workshop/content/431960/1085693667/scene.pkg', 0);";
            let st = Command::new("sqlite3")
                .args(["-init", "/dev/null", &db_path.to_string_lossy(), init_sql])
                .status()
                .expect("sqlite3 init");
            assert!(st.success());

            assert_eq!(
                query_waywallen_db_id(&db_path, "we:3800447931").as_deref(),
                Some("4331")
            );
            assert_eq!(
                query_waywallen_db_id(&db_path, "3800447931").as_deref(),
                Some("4331")
            );
            assert_eq!(
                query_waywallen_db_id(&db_path, "we:4331").as_deref(),
                Some("4331")
            );
            assert_eq!(
                query_waywallen_db_id(
                    &db_path,
                    "/home/u/.steam/steam/steamapps/workshop/content/431960/1085693667/scene.pkg"
                )
                .as_deref(),
                Some("270")
            );
            assert_eq!(query_waywallen_db_id(&db_path, "9999999999"), None);

            let _ = fs::remove_dir_all(&dir);
        }
    }
}
