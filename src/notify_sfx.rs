use std::f64::consts::{PI, TAU};
use std::fs;
use std::io::{Read, Write};
use std::os::unix::fs::{MetadataExt, OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{SystemTime, UNIX_EPOCH};

use crate::codec::json_escape;
use crate::linker::expand_home;
use crate::system::which_exists;
use crate::theme;

pub const SAMPLE_RATE: u32 = 48_000;
pub const CHANNELS: u16 = 2;
pub const BITS_PER_SAMPLE: u16 = 16;
pub const WAV_HEADER_LEN: usize = 44;
pub const MAX_PEAK_AMPLITUDE: f64 = 0.82;

const FREEDESKTOP_CRITICAL_CANDIDATES: &[&str] = &[
    "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga",
    "/usr/share/sounds/freedesktop/stereo/bell.oga",
];

const FREEDESKTOP_STANDARD_CANDIDATES: &[&str] = &[
    "/usr/share/sounds/freedesktop/stereo/message-new-instant.oga",
    "/usr/share/sounds/freedesktop/stereo/bell.oga",
];

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SfxPreset {
    Crystal,
    Chime,
    Droplet,
    Pulse,
    Urgent,
    Radar,
}

pub const SYNTHESIZED_PRESETS: &[SfxPreset] = &[
    SfxPreset::Crystal,
    SfxPreset::Chime,
    SfxPreset::Droplet,
    SfxPreset::Pulse,
    SfxPreset::Urgent,
    SfxPreset::Radar,
];

impl SfxPreset {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Crystal => "crystal",
            Self::Chime => "chime",
            Self::Droplet => "droplet",
            Self::Pulse => "pulse",
            Self::Urgent => "urgent",
            Self::Radar => "radar",
        }
    }

    pub fn from_name(name: &str) -> Option<Self> {
        match name.trim().to_ascii_lowercase().as_str() {
            "crystal" => Some(Self::Crystal),
            "chime" => Some(Self::Chime),
            "droplet" => Some(Self::Droplet),
            "pulse" => Some(Self::Pulse),
            "urgent" => Some(Self::Urgent),
            "radar" => Some(Self::Radar),
            _ => None,
        }
    }

    pub fn label(&self) -> &'static str {
        match self {
            Self::Crystal => "Cristal",
            Self::Chime => "Campana",
            Self::Droplet => "Gota",
            Self::Pulse => "Pulso",
            Self::Urgent => "Urgente",
            Self::Radar => "Radar",
        }
    }

    pub fn description(&self) -> &'static str {
        match self {
            Self::Crystal => {
                "Arpegio armónico cristalino (C6 -> G6 -> E7) con destello suave de segundo armónico"
            }
            Self::Chime => {
                "Acorde cálido de novena mayor estilo Rhodes/marimba (F5+A5 -> C6+G6)"
            }
            Self::Droplet => {
                "Gota orgánica ascendente (520 -> 1380 Hz) con estela resonante delicada"
            }
            Self::Pulse => {
                "Doble pulso táctil aterciopelado en registro medio-bajo (G4 -> D5)"
            }
            Self::Urgent => {
                "Doble tríada nítida para alertas críticas (A5+E6 -> C6+G6+C7)"
            }
            Self::Radar => {
                "Ping de sónar resonante en D6 seguido de eco estéreo atenuado (+190 ms)"
            }
        }
    }

    pub fn kind(&self) -> &'static str {
        "synthesized"
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SoundPresetInfo {
    pub id: &'static str,
    pub label: &'static str,
    pub description: &'static str,
    pub path: PathBuf,
    pub kind: &'static str,
    pub generated_now: bool,
}

impl SoundPresetInfo {
    pub fn to_json(&self) -> String {
        format!(
            "{{\"id\":\"{}\",\"label\":\"{}\",\"description\":\"{}\",\"path\":\"{}\",\"kind\":\"{}\"}}",
            json_escape(self.id),
            json_escape(self.label),
            json_escape(self.description),
            json_escape(&self.path.to_string_lossy()),
            json_escape(self.kind),
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EnsureReport {
    pub dir: PathBuf,
    pub generated_count: usize,
    pub items: Vec<SoundPresetInfo>,
}

impl EnsureReport {
    pub fn to_json(&self) -> String {
        let files_json = self
            .items
            .iter()
            .map(SoundPresetInfo::to_json)
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "{{\"ok\":true,\"dir\":\"{}\",\"count\":{},\"generated\":{},\"presets\":[{}]}}",
            json_escape(&self.dir.to_string_lossy()),
            self.items.len(),
            self.generated_count,
            files_json,
        )
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResolvedSound {
    pub requested_preset: String,
    pub resolved_id: String,
    pub path: PathBuf,
    pub fallback_used: bool,
    pub is_wav: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum PlayOutcome {
    Muted,
    Played {
        requested_preset: String,
        resolved_id: String,
        path: PathBuf,
        backend: &'static str,
        volume: u8,
        critical: bool,
        sync: bool,
        fallback_used: bool,
    },
}

impl PlayOutcome {
    pub fn to_json(&self) -> String {
        match self {
            Self::Muted => "{\"ok\":true,\"skipped\":\"muted\"}".to_string(),
            Self::Played {
                requested_preset,
                resolved_id,
                path,
                backend,
                volume,
                critical,
                sync,
                fallback_used,
            } => format!(
                "{{\"ok\":true,\"preset\":\"{}\",\"resolved\":\"{}\",\"path\":\"{}\",\"backend\":\"{}\",\"volume\":{},\"critical\":{},\"sync\":{},\"fallback\":{}}}",
                json_escape(requested_preset),
                json_escape(resolved_id),
                json_escape(&path.to_string_lossy()),
                json_escape(backend),
                volume,
                critical,
                sync,
                fallback_used,
            ),
        }
    }
}

#[derive(Clone, Copy)]
struct BellVoice {
    start_sec: f64,
    end_sec: f64,
    freq_hz: f64,
    detune_hz: f64,
    attack_sec: f64,
    release_sec: f64,
    tau_fund: f64,
    harm2_gain: f64,
    tau_harm2: f64,
    harm3_gain: f64,
    tau_harm3: f64,
    sub_gain: f64,
    tau_sub: f64,
    gain_l: f64,
    gain_r: f64,
}

fn raised_cosine_fade_in(t_sec: f64, attack_sec: f64) -> f64 {
    if t_sec <= 0.0 {
        0.0
    } else if attack_sec <= 0.0 || t_sec >= attack_sec {
        1.0
    } else {
        0.5 * (1.0 - (PI * t_sec / attack_sec).cos())
    }
}

fn raised_cosine_fade_out(remaining_sec: f64, release_sec: f64) -> f64 {
    if remaining_sec <= 0.0 {
        0.0
    } else if release_sec <= 0.0 || remaining_sec >= release_sec {
        1.0
    } else {
        0.5 * (1.0 - (PI * remaining_sec / release_sec).cos())
    }
}

fn add_bell_voice(buf_l: &mut [f64], buf_r: &mut [f64], v: BellVoice) {
    let fs = f64::from(SAMPLE_RATE);
    let total_frames = buf_l.len().min(buf_r.len());
    let start_idx = ((v.start_sec * fs).round() as usize).min(total_frames);
    let end_idx = ((v.end_sec * fs).round() as usize).min(total_frames);
    if end_idx <= start_idx + 2 {
        return;
    }

    let freq_l = (v.freq_hz - v.detune_hz).max(20.0);
    let freq_r = (v.freq_hz + v.detune_hz).max(20.0);
    let omega_l = TAU * freq_l;
    let omega_r = TAU * freq_r;
    let span_frames = end_idx - start_idx;

    for offset in 0..span_frames {
        let idx = start_idx + offset;
        let t = offset as f64 / fs;
        let rem = (span_frames - 1 - offset) as f64 / fs;
        let edge = raised_cosine_fade_in(t, v.attack_sec) * raised_cosine_fade_out(rem, v.release_sec);
        if edge <= 0.0 {
            continue;
        }

        let env_fund = (-t / v.tau_fund).exp();
        let mut sig_l = env_fund * (omega_l * t).sin();
        let mut sig_r = env_fund * (omega_r * t).sin();

        if v.harm2_gain > 0.0 {
            let e2 = v.harm2_gain * (-t / v.tau_harm2).exp();
            sig_l += e2 * (2.0 * omega_l * t).sin();
            sig_r += e2 * (2.0 * omega_r * t).sin();
        }
        if v.harm3_gain > 0.0 {
            let e3 = v.harm3_gain * (-t / v.tau_harm3).exp();
            sig_l += e3 * (3.0 * omega_l * t).sin();
            sig_r += e3 * (3.0 * omega_r * t).sin();
        }
        if v.sub_gain > 0.0 {
            let es = v.sub_gain * (-t / v.tau_sub).exp();
            sig_l += es * (0.5 * omega_l * t).sin();
            sig_r += es * (0.5 * omega_r * t).sin();
        }

        buf_l[idx] += edge * v.gain_l * sig_l;
        buf_r[idx] += edge * v.gain_r * sig_r;
    }
}

fn encode_stereo_pcm16_wav(mut buf_l: Vec<f64>, mut buf_r: Vec<f64>, target_peak: f64) -> Vec<u8> {
    let frames = buf_l.len().min(buf_r.len());
    let fs = f64::from(SAMPLE_RATE);

    // Envolvente maestra anti-click: ataque coseno alzado de 6.5 ms y cola suave de 12 ms
    let global_attack_sec = 0.0065;
    let global_release_sec = 0.012;
    for i in 0..frames {
        let t = i as f64 / fs;
        let rem = (frames.saturating_sub(1 + i)) as f64 / fs;
        let guard =
            raised_cosine_fade_in(t, global_attack_sec) * raised_cosine_fade_out(rem, global_release_sec);
        buf_l[i] *= guard;
        buf_r[i] *= guard;
    }

    let mut raw_peak = 0.0_f64;
    for i in 0..frames {
        raw_peak = raw_peak.max(buf_l[i].abs()).max(buf_r[i].abs());
    }

    let safe_ceiling = target_peak.clamp(0.10, MAX_PEAK_AMPLITUDE - 0.01);
    let scale = if raw_peak > 1e-9 {
        safe_ceiling / raw_peak
    } else {
        0.0
    };

    let max_i16_val = (MAX_PEAK_AMPLITUDE * f64::from(i16::MAX)).floor() as i16;
    let data_len_bytes = (frames * usize::from(CHANNELS) * 2) as u32;
    let byte_rate = SAMPLE_RATE * u32::from(CHANNELS) * u32::from(BITS_PER_SAMPLE / 8);
    let block_align = CHANNELS * (BITS_PER_SAMPLE / 8);

    let mut out = Vec::with_capacity(WAV_HEADER_LEN + data_len_bytes as usize);
    out.extend_from_slice(b"RIFF");
    out.extend_from_slice(&(36u32 + data_len_bytes).to_le_bytes());
    out.extend_from_slice(b"WAVE");
    out.extend_from_slice(b"fmt ");
    out.extend_from_slice(&16u32.to_le_bytes());
    out.extend_from_slice(&1u16.to_le_bytes());
    out.extend_from_slice(&CHANNELS.to_le_bytes());
    out.extend_from_slice(&SAMPLE_RATE.to_le_bytes());
    out.extend_from_slice(&byte_rate.to_le_bytes());
    out.extend_from_slice(&block_align.to_le_bytes());
    out.extend_from_slice(&BITS_PER_SAMPLE.to_le_bytes());
    out.extend_from_slice(b"data");
    out.extend_from_slice(&data_len_bytes.to_le_bytes());

    for i in 0..frames {
        let sl = (buf_l[i] * scale * f64::from(i16::MAX))
            .round()
            .clamp(-f64::from(max_i16_val), f64::from(max_i16_val)) as i16;
        let sr = (buf_r[i] * scale * f64::from(i16::MAX))
            .round()
            .clamp(-f64::from(max_i16_val), f64::from(max_i16_val)) as i16;
        out.extend_from_slice(&sl.to_le_bytes());
        out.extend_from_slice(&sr.to_le_bytes());
    }

    out
}

/// Sintetiza en memoria un archivo `.wav` estéreo PCM de 16 bits a 48,000 Hz libre de clicks y clipping.
pub fn synthesize_preset_wav(preset: SfxPreset) -> Vec<u8> {
    let fs = f64::from(SAMPLE_RATE);
    match preset {
        SfxPreset::Crystal => {
            // ~280ms: C6 (1046.5 Hz) -> G6 (1568.0 Hz) -> E7 (2637.0 Hz) arpegio de cristal
            let dur = 0.280;
            let frames = (dur * fs).round() as usize;
            let mut l = vec![0.0; frames];
            let mut r = vec![0.0; frames];

            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.0,
                    end_sec: dur,
                    freq_hz: 1046.50,
                    detune_hz: 1.25,
                    attack_sec: 0.0075,
                    release_sec: 0.012,
                    tau_fund: 0.115,
                    harm2_gain: 0.18,
                    tau_harm2: 0.062,
                    harm3_gain: 0.0,
                    tau_harm3: 0.04,
                    sub_gain: 0.10,
                    tau_sub: 0.090,
                    gain_l: 0.56,
                    gain_r: 0.48,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.056,
                    end_sec: dur,
                    freq_hz: 1568.00,
                    detune_hz: 1.40,
                    attack_sec: 0.0075,
                    release_sec: 0.012,
                    tau_fund: 0.105,
                    harm2_gain: 0.15,
                    tau_harm2: 0.055,
                    harm3_gain: 0.0,
                    tau_harm3: 0.04,
                    sub_gain: 0.08,
                    tau_sub: 0.080,
                    gain_l: 0.50,
                    gain_r: 0.52,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.114,
                    end_sec: dur,
                    freq_hz: 2637.02,
                    detune_hz: 1.50,
                    attack_sec: 0.0080,
                    release_sec: 0.012,
                    tau_fund: 0.095,
                    harm2_gain: 0.11,
                    tau_harm2: 0.042,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.12,
                    tau_sub: 0.075,
                    gain_l: 0.45,
                    gain_r: 0.55,
                },
            );

            encode_stereo_pcm16_wav(l, r, 0.78)
        }
        SfxPreset::Chime => {
            // ~320ms: F5 (698.46 Hz) + A5 (880 Hz) -> C6 (1046.5 Hz) + G6 (1568 Hz) acorde Fmaj9 Rhodes/marimba
            let dur = 0.320;
            let frames = (dur * fs).round() as usize;
            let mut l = vec![0.0; frames];
            let mut r = vec![0.0; frames];

            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.0,
                    end_sec: dur,
                    freq_hz: 698.46,
                    detune_hz: 1.15,
                    attack_sec: 0.0085,
                    release_sec: 0.012,
                    tau_fund: 0.165,
                    harm2_gain: 0.20,
                    tau_harm2: 0.065,
                    harm3_gain: 0.04,
                    tau_harm3: 0.035,
                    sub_gain: 0.12,
                    tau_sub: 0.120,
                    gain_l: 0.46,
                    gain_r: 0.42,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.010,
                    end_sec: dur,
                    freq_hz: 880.00,
                    detune_hz: 1.35,
                    attack_sec: 0.0085,
                    release_sec: 0.012,
                    tau_fund: 0.155,
                    harm2_gain: 0.16,
                    tau_harm2: 0.060,
                    harm3_gain: 0.03,
                    tau_harm3: 0.032,
                    sub_gain: 0.0,
                    tau_sub: 0.1,
                    gain_l: 0.40,
                    gain_r: 0.46,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.072,
                    end_sec: dur,
                    freq_hz: 1046.50,
                    detune_hz: 1.45,
                    attack_sec: 0.0085,
                    release_sec: 0.012,
                    tau_fund: 0.140,
                    harm2_gain: 0.14,
                    tau_harm2: 0.055,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.0,
                    tau_sub: 0.1,
                    gain_l: 0.44,
                    gain_r: 0.38,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.088,
                    end_sec: dur,
                    freq_hz: 1568.00,
                    detune_hz: 1.50,
                    attack_sec: 0.0085,
                    release_sec: 0.012,
                    tau_fund: 0.125,
                    harm2_gain: 0.12,
                    tau_harm2: 0.050,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.0,
                    tau_sub: 0.1,
                    gain_l: 0.36,
                    gain_r: 0.44,
                },
            );

            encode_stereo_pcm16_wav(l, r, 0.77)
        }
        SfxPreset::Droplet => {
            // ~165ms: barrido exponencial ascendente continuo en fase (520 Hz -> 1380 Hz) + cola resonante
            let dur = 0.165;
            let frames = (dur * fs).round() as usize;
            let mut l = vec![0.0; frames];
            let mut r = vec![0.0; frames];

            let sweep_dur = 0.076;
            let f_start = 520.0_f64;
            let f_end = 1380.0_f64;
            let ratio = f_end / f_start;
            let mut phi_l = 0.0_f64;
            let mut phi_r = 0.0_f64;

            for i in 0..frames {
                let t = i as f64 / fs;
                let rem = (frames - 1 - i) as f64 / fs;
                let u = (t / sweep_dur).min(1.0);
                let shaped = 1.0 - (1.0 - u) * (1.0 - u);
                let f_inst = f_start * ratio.powf(shaped);

                let env = (0.78 * (-t / 0.048).exp() + 0.25 * (-t / 0.076).exp())
                    * raised_cosine_fade_in(t, 0.0065)
                    * raised_cosine_fade_out(rem, 0.012);
                let glint = 0.09 * (-t / 0.028).exp();

                l[i] = env * (phi_l.sin() + glint * (2.0 * phi_l).sin());
                r[i] = env * (phi_r.sin() + glint * (2.0 * phi_r).sin());

                phi_l += TAU * (f_inst - 1.35) / fs;
                phi_r += TAU * (f_inst + 1.35) / fs;
            }

            encode_stereo_pcm16_wav(l, r, 0.76)
        }
        SfxPreset::Pulse => {
            // ~200ms: doble toque aterciopelado G4 (392 Hz) -> D5 (587.33 Hz)
            let dur = 0.200;
            let frames = (dur * fs).round() as usize;
            let mut l = vec![0.0; frames];
            let mut r = vec![0.0; frames];

            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.0,
                    end_sec: 0.096,
                    freq_hz: 392.00,
                    detune_hz: 1.10,
                    attack_sec: 0.0080,
                    release_sec: 0.012,
                    tau_fund: 0.045,
                    harm2_gain: 0.18,
                    tau_harm2: 0.032,
                    harm3_gain: 0.03,
                    tau_harm3: 0.022,
                    sub_gain: 0.0,
                    tau_sub: 0.05,
                    gain_l: 0.56,
                    gain_r: 0.50,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.090,
                    end_sec: dur,
                    freq_hz: 587.33,
                    detune_hz: 1.35,
                    attack_sec: 0.0080,
                    release_sec: 0.012,
                    tau_fund: 0.056,
                    harm2_gain: 0.15,
                    tau_harm2: 0.038,
                    harm3_gain: 0.02,
                    tau_harm3: 0.024,
                    sub_gain: 0.08,
                    tau_sub: 0.048,
                    gain_l: 0.50,
                    gain_r: 0.58,
                },
            );

            encode_stereo_pcm16_wav(l, r, 0.74)
        }
        SfxPreset::Urgent => {
            // ~400ms: dos pulsos nítidos (880 + 1318.5 Hz) -> +180ms -> (1046.5 + 1568 + destello 2093 Hz)
            let dur = 0.400;
            let frames = (dur * fs).round() as usize;
            let mut l = vec![0.0; frames];
            let mut r = vec![0.0; frames];

            // Pulso 1 (0..174ms): A5 + E6
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.0,
                    end_sec: 0.174,
                    freq_hz: 880.00,
                    detune_hz: 1.30,
                    attack_sec: 0.0070,
                    release_sec: 0.012,
                    tau_fund: 0.085,
                    harm2_gain: 0.14,
                    tau_harm2: 0.045,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.12,
                    tau_sub: 0.070,
                    gain_l: 0.48,
                    gain_r: 0.44,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.0,
                    end_sec: 0.174,
                    freq_hz: 1318.51,
                    detune_hz: 1.45,
                    attack_sec: 0.0070,
                    release_sec: 0.012,
                    tau_fund: 0.078,
                    harm2_gain: 0.10,
                    tau_harm2: 0.040,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.0,
                    tau_sub: 0.06,
                    gain_l: 0.40,
                    gain_r: 0.46,
                },
            );

            // Pulso 2 (+180ms..400ms): C6 + G6 + destello suave C7 (2093 Hz)
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.180,
                    end_sec: dur,
                    freq_hz: 1046.50,
                    detune_hz: 1.35,
                    attack_sec: 0.0070,
                    release_sec: 0.012,
                    tau_fund: 0.110,
                    harm2_gain: 0.12,
                    tau_harm2: 0.052,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.12,
                    tau_sub: 0.085,
                    gain_l: 0.46,
                    gain_r: 0.42,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.180,
                    end_sec: dur,
                    freq_hz: 1568.00,
                    detune_hz: 1.50,
                    attack_sec: 0.0070,
                    release_sec: 0.012,
                    tau_fund: 0.100,
                    harm2_gain: 0.08,
                    tau_harm2: 0.045,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.0,
                    tau_sub: 0.06,
                    gain_l: 0.38,
                    gain_r: 0.44,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.186,
                    end_sec: dur,
                    freq_hz: 2093.00,
                    detune_hz: 1.50,
                    attack_sec: 0.0080,
                    release_sec: 0.012,
                    tau_fund: 0.085,
                    harm2_gain: 0.0,
                    tau_harm2: 0.04,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.0,
                    tau_sub: 0.06,
                    gain_l: 0.22,
                    gain_r: 0.25,
                },
            );

            encode_stereo_pcm16_wav(l, r, 0.80)
        }
        SfxPreset::Radar => {
            // ~420ms: ping de sónar resonante D6 (1174.66 Hz) + eco estéreo atenuado (0.38x) a +190ms
            let dur = 0.420;
            let frames = (dur * fs).round() as usize;
            let mut l = vec![0.0; frames];
            let mut r = vec![0.0; frames];

            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.0,
                    end_sec: dur,
                    freq_hz: 1174.66,
                    detune_hz: 1.40,
                    attack_sec: 0.0075,
                    release_sec: 0.012,
                    tau_fund: 0.088,
                    harm2_gain: 0.14,
                    tau_harm2: 0.044,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.12,
                    tau_sub: 0.075,
                    gain_l: 1.04,
                    gain_r: 0.96,
                },
            );
            add_bell_voice(
                &mut l,
                &mut r,
                BellVoice {
                    start_sec: 0.190,
                    end_sec: dur,
                    freq_hz: 1174.66,
                    detune_hz: 1.50,
                    attack_sec: 0.0075,
                    release_sec: 0.012,
                    tau_fund: 0.095,
                    harm2_gain: 0.07,
                    tau_harm2: 0.040,
                    harm3_gain: 0.0,
                    tau_harm3: 0.03,
                    sub_gain: 0.10,
                    tau_sub: 0.075,
                    gain_l: 0.38 * 0.92,
                    gain_r: 0.38 * 1.08,
                },
            );

            encode_stereo_pcm16_wav(l, r, 0.78)
        }
    }
}

fn current_uid() -> u32 {
    fs::metadata("/proc/self")
        .map(|m| m.uid())
        .unwrap_or(1000)
}

pub fn sounds_runtime_dir() -> PathBuf {
    if let Ok(xdg) = std::env::var("XDG_RUNTIME_DIR")
        && !xdg.trim().is_empty()
    {
        return PathBuf::from(xdg.trim()).join("nimbo/sounds");
    }
    let uid = current_uid();
    PathBuf::from(format!("/tmp/nimbo-{uid}/sounds"))
}

fn ensure_private_sounds_dir(dir: &Path) -> Result<(), String> {
    fs::create_dir_all(dir)
        .map_err(|e| format!("No se pudo crear directorio de sonidos '{}': {e}", dir.display()))?;
    if let Some(parent) = dir.parent() {
        let _ = fs::set_permissions(parent, fs::Permissions::from_mode(0o700));
    }
    fs::set_permissions(dir, fs::Permissions::from_mode(0o700)).map_err(|e| {
        format!(
            "No se pudieron ajustar permisos 0700 en '{}': {e}",
            dir.display()
        )
    })
}

pub fn is_valid_cached_wav(path: &Path) -> bool {
    let Ok(meta) = fs::metadata(path) else {
        return false;
    };
    if !meta.is_file() || meta.len() <= WAV_HEADER_LEN as u64 {
        return false;
    }
    let Ok(mut f) = fs::File::open(path) else {
        return false;
    };
    let mut hdr = [0u8; WAV_HEADER_LEN];
    if f.read_exact(&mut hdr).is_err() {
        return false;
    }
    &hdr[0..4] == b"RIFF"
        && &hdr[8..12] == b"WAVE"
        && &hdr[12..16] == b"fmt "
        && u16::from_le_bytes([hdr[20], hdr[21]]) == 1
        && u16::from_le_bytes([hdr[22], hdr[23]]) == CHANNELS
        && u32::from_le_bytes([hdr[24], hdr[25], hdr[26], hdr[27]]) == SAMPLE_RATE
        && u16::from_le_bytes([hdr[34], hdr[35]]) == BITS_PER_SAMPLE
        && &hdr[36..40] == b"data"
}

pub fn ensure_preset_wav_in(dir: &Path, preset: SfxPreset) -> Result<(PathBuf, bool), String> {
    ensure_private_sounds_dir(dir)?;
    let final_path = dir.join(format!("{}.wav", preset.as_str()));
    if is_valid_cached_wav(&final_path) {
        return Ok((final_path, false));
    }

    let wav_bytes = synthesize_preset_wav(preset);
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.subsec_nanos())
        .unwrap_or(0);
    let tmp_path = dir.join(format!(
        ".{}.wav.tmp.{}.{}",
        preset.as_str(),
        std::process::id(),
        nanos
    ));

    let mut file = fs::OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o644)
        .open(&tmp_path)
        .map_err(|e| format!("Error creando temporal '{}': {e}", tmp_path.display()))?;

    if let Err(e) = file.write_all(&wav_bytes).and_then(|()| file.flush()) {
        drop(file);
        let _ = fs::remove_file(&tmp_path);
        return Err(format!(
            "Error escribiendo WAV temporal '{}': {e}",
            tmp_path.display()
        ));
    }
    drop(file);

    fs::rename(&tmp_path, &final_path).map_err(|e| {
        let _ = fs::remove_file(&tmp_path);
        format!(
            "Error renombrando '{}' -> '{}': {e}",
            tmp_path.display(),
            final_path.display()
        )
    })?;

    Ok((final_path, true))
}

pub fn ensure_all_presets_in(dir: &Path) -> Result<EnsureReport, String> {
    ensure_private_sounds_dir(dir)?;
    let mut items = Vec::with_capacity(SYNTHESIZED_PRESETS.len());
    let mut generated_count = 0usize;

    for &preset in SYNTHESIZED_PRESETS {
        let (path, generated_now) = ensure_preset_wav_in(dir, preset)?;
        if generated_now {
            generated_count += 1;
        }
        items.push(SoundPresetInfo {
            id: preset.as_str(),
            label: preset.label(),
            description: preset.description(),
            path,
            kind: preset.kind(),
            generated_now,
        });
    }

    Ok(EnsureReport {
        dir: dir.to_path_buf(),
        generated_count,
        items,
    })
}

pub fn ensure_all_presets() -> Result<EnsureReport, String> {
    let primary = sounds_runtime_dir();
    match ensure_all_presets_in(&primary) {
        Ok(rep) => Ok(rep),
        Err(_) => {
            let fallback = PathBuf::from(format!("/tmp/nimbo-{}/sounds", current_uid()));
            ensure_all_presets_in(&fallback)
        }
    }
}

fn ensure_preset_with_fallback(preset: SfxPreset) -> Result<PathBuf, String> {
    let primary = sounds_runtime_dir();
    match ensure_preset_wav_in(&primary, preset) {
        Ok((p, _)) => Ok(p),
        Err(_) => {
            let fallback = PathBuf::from(format!("/tmp/nimbo-{}/sounds", current_uid()));
            ensure_preset_wav_in(&fallback, preset).map(|(p, _)| p)
        }
    }
}

fn is_existing_regular_audio_file(path: &Path) -> bool {
    fs::metadata(path).is_ok_and(|m| m.is_file() && m.len() > 0)
}

fn has_wav_extension(path: &Path) -> bool {
    path.extension()
        .and_then(|e| e.to_str())
        .is_some_and(|e| e.eq_ignore_ascii_case("wav"))
}

pub fn resolve_sound_target_in(
    root: &Path,
    sounds_dir: &Path,
    preset_raw: &str,
    custom_arg: Option<&str>,
    critical: bool,
) -> Result<ResolvedSound, String> {
    let req = preset_raw.trim();
    let req_norm = if req.is_empty() {
        "crystal".to_string()
    } else {
        req.to_ascii_lowercase()
    };

    if let Some(sfx) = SfxPreset::from_name(&req_norm) {
        let (path, _) = ensure_preset_wav_in(sounds_dir, sfx)?;
        return Ok(ResolvedSound {
            requested_preset: req_norm,
            resolved_id: sfx.as_str().to_string(),
            path,
            fallback_used: false,
            is_wav: true,
        });
    }

    let fallback_sfx = if critical {
        SfxPreset::Urgent
    } else {
        SfxPreset::Crystal
    };

    match req_norm.as_str() {
        "system" => {
            let candidates = if critical {
                FREEDESKTOP_CRITICAL_CANDIDATES
            } else {
                FREEDESKTOP_STANDARD_CANDIDATES
            };
            for &cand in candidates {
                let p = Path::new(cand);
                if is_existing_regular_audio_file(p) {
                    return Ok(ResolvedSound {
                        requested_preset: req_norm,
                        resolved_id: "system".to_string(),
                        path: p.to_path_buf(),
                        fallback_used: false,
                        is_wav: has_wav_extension(p),
                    });
                }
            }
            let (path, _) = ensure_preset_wav_in(sounds_dir, fallback_sfx)?;
            Ok(ResolvedSound {
                requested_preset: req_norm,
                resolved_id: fallback_sfx.as_str().to_string(),
                path,
                fallback_used: true,
                is_wav: true,
            })
        }
        "custom" => {
            let cfg_fallback = if custom_arg.is_some_and(|s| !s.trim().is_empty()) {
                None
            } else {
                theme::get_schema_key(root, "notifications.sound_custom_path")
                    .ok()
                    .map(|(_, r)| r.value)
                    .filter(|s| !s.trim().is_empty())
            };
            let raw_custom = custom_arg
                .filter(|s| !s.trim().is_empty())
                .or(cfg_fallback.as_deref());

            if let Some(raw_path) = raw_custom {
                let trimmed = raw_path.trim();
                let unquoted = trimmed
                    .strip_prefix('"')
                    .and_then(|s| s.strip_suffix('"'))
                    .unwrap_or(trimmed);
                if !unquoted.is_empty() && !unquoted.contains('\0') {
                    let expanded = expand_home(unquoted);
                    if is_existing_regular_audio_file(&expanded) {
                        let is_wav = has_wav_extension(&expanded);
                        return Ok(ResolvedSound {
                            requested_preset: req_norm,
                            resolved_id: "custom".to_string(),
                            path: expanded,
                            fallback_used: false,
                            is_wav,
                        });
                    }
                }
            }

            let (path, _) = ensure_preset_wav_in(sounds_dir, fallback_sfx)?;
            Ok(ResolvedSound {
                requested_preset: req_norm,
                resolved_id: fallback_sfx.as_str().to_string(),
                path,
                fallback_used: true,
                is_wav: true,
            })
        }
        other => Err(format!(
            "Preset de sonido desconocido: '{other}'. Usa crystal, chime, droplet, pulse, urgent, radar, system o custom."
        )),
    }
}

fn spawn_or_wait_player(bin: &str, args: &[String], sync: bool) -> Result<(), String> {
    let mut cmd = Command::new(bin);
    cmd.args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(if sync { Stdio::piped() } else { Stdio::null() });

    if sync {
        let out = cmd
            .output()
            .map_err(|e| format!("Fallo ejecutando '{bin}': {e}"))?;
        if out.status.success() {
            Ok(())
        } else {
            let err_txt = String::from_utf8_lossy(&out.stderr);
            Err(format!(
                "'{bin}' terminó con código {:?}: {}",
                out.status.code(),
                err_txt.trim()
            ))
        }
    } else {
        cmd.spawn()
            .map(|_child| ())
            .map_err(|e| format!("Fallo lanzando '{bin}' en segundo plano: {e}"))
    }
}

pub fn play_sound_fx(
    root: &Path,
    preset: &str,
    volume: u8,
    custom_path: Option<&str>,
    critical: bool,
    sync: bool,
) -> Result<PlayOutcome, String> {
    let clamped_vol = volume.min(100);
    if clamped_vol == 0 {
        return Ok(PlayOutcome::Muted);
    }

    let primary_dir = sounds_runtime_dir();
    let resolved = match resolve_sound_target_in(root, &primary_dir, preset, custom_path, critical)
    {
        Ok(r) => r,
        Err(e) if preset.trim().eq_ignore_ascii_case("crystal")
            || SfxPreset::from_name(preset).is_some()
            || matches!(
                preset.trim().to_ascii_lowercase().as_str(),
                "system" | "custom"
            ) =>
        {
            let fallback_dir = PathBuf::from(format!("/tmp/nimbo-{}/sounds", current_uid()));
            resolve_sound_target_in(root, &fallback_dir, preset, custom_path, critical)
                .map_err(|_| e)?
        }
        Err(e) => return Err(e),
    };

    let file_str = resolved.path.to_string_lossy().into_owned();
    let mut last_err = String::new();

    if which_exists("pw-play") {
        let vol_ratio = format!("{:.2}", f64::from(clamped_vol) / 100.0);
        let args = vec![
            "--volume".to_string(),
            vol_ratio,
            "--media-role=Notification".to_string(),
            file_str.clone(),
        ];
        match spawn_or_wait_player("pw-play", &args, sync) {
            Ok(()) => {
                return Ok(PlayOutcome::Played {
                    requested_preset: resolved.requested_preset,
                    resolved_id: resolved.resolved_id,
                    path: resolved.path,
                    backend: "pw-play",
                    volume: clamped_vol,
                    critical,
                    sync,
                    fallback_used: resolved.fallback_used,
                });
            }
            Err(e) => last_err = e,
        }
    }

    if which_exists("paplay") {
        let pa_vol = ((u32::from(clamped_vol) * 65536 + 50) / 100).min(65536);
        let args = vec![
            format!("--volume={pa_vol}"),
            "--property=media.role=event".to_string(),
            file_str,
        ];
        match spawn_or_wait_player("paplay", &args, sync) {
            Ok(()) => {
                return Ok(PlayOutcome::Played {
                    requested_preset: resolved.requested_preset,
                    resolved_id: resolved.resolved_id,
                    path: resolved.path,
                    backend: "paplay",
                    volume: clamped_vol,
                    critical,
                    sync,
                    fallback_used: resolved.fallback_used,
                });
            }
            Err(e) => last_err = e,
        }
    }

    if which_exists("aplay") {
        let (wav_path, used_fb) = if resolved.is_wav {
            (resolved.path.clone(), resolved.fallback_used)
        } else {
            let fb_sfx = if critical {
                SfxPreset::Urgent
            } else {
                SfxPreset::Crystal
            };
            (ensure_preset_with_fallback(fb_sfx)?, true)
        };
        let args = vec!["-q".to_string(), wav_path.to_string_lossy().into_owned()];
        match spawn_or_wait_player("aplay", &args, sync) {
            Ok(()) => {
                return Ok(PlayOutcome::Played {
                    requested_preset: resolved.requested_preset,
                    resolved_id: resolved.resolved_id,
                    path: wav_path,
                    backend: "aplay",
                    volume: clamped_vol,
                    critical,
                    sync,
                    fallback_used: used_fb,
                });
            }
            Err(e) => last_err = e,
        }
    }

    if last_err.is_empty() {
        Err("No se encontró ningún reproductor compatible en PATH (pw-play, paplay o aplay)."
            .to_string())
    } else {
        Err(last_err)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_all_six_presets_valid_riff_wave_zero_clipping_and_nonzero_rms() {
        let max_allowed_i16 = (MAX_PEAK_AMPLITUDE * f64::from(i16::MAX)).ceil() as i32;

        for &preset in SYNTHESIZED_PRESETS {
            let wav = synthesize_preset_wav(preset);
            assert!(
                wav.len() > WAV_HEADER_LEN + 4096,
                "WAV demasiado corto para {}",
                preset.as_str()
            );

            // Cabecera RIFF/WAVE canónica de 44 bytes: 48,000 Hz, estéreo, PCM 16-bit
            assert_eq!(&wav[0..4], b"RIFF");
            assert_eq!(&wav[8..12], b"WAVE");
            assert_eq!(&wav[12..16], b"fmt ");
            assert_eq!(u32::from_le_bytes(wav[16..20].try_into().unwrap()), 16);
            assert_eq!(u16::from_le_bytes(wav[20..22].try_into().unwrap()), 1);
            assert_eq!(
                u16::from_le_bytes(wav[22..24].try_into().unwrap()),
                CHANNELS
            );
            assert_eq!(
                u32::from_le_bytes(wav[24..28].try_into().unwrap()),
                SAMPLE_RATE
            );
            assert_eq!(
                u32::from_le_bytes(wav[28..32].try_into().unwrap()),
                SAMPLE_RATE * 4
            );
            assert_eq!(u16::from_le_bytes(wav[32..34].try_into().unwrap()), 4);
            assert_eq!(
                u16::from_le_bytes(wav[34..36].try_into().unwrap()),
                BITS_PER_SAMPLE
            );
            assert_eq!(&wav[36..40], b"data");

            let riff_size = u32::from_le_bytes(wav[4..8].try_into().unwrap()) as usize;
            let data_size = u32::from_le_bytes(wav[40..44].try_into().unwrap()) as usize;
            assert_eq!(riff_size + 8, wav.len());
            assert_eq!(WAV_HEADER_LEN + data_size, wav.len());
            assert_eq!(data_size % 4, 0);

            let pcm = &wav[WAV_HEADER_LEN..];
            let frames = data_size / 4;
            let mut peak_abs: i32 = 0;
            let mut sum_sq_l = 0.0_f64;
            let mut sum_sq_r = 0.0_f64;
            let mut stereo_diff_energy = 0.0_f64;

            for frame_idx in 0..frames {
                let off = frame_idx * 4;
                let sl = i16::from_le_bytes([pcm[off], pcm[off + 1]]);
                let sr = i16::from_le_bytes([pcm[off + 2], pcm[off + 3]]);
                peak_abs = peak_abs.max(i32::from(sl).abs()).max(i32::from(sr).abs());

                let fl = f64::from(sl) / f64::from(i16::MAX);
                let fr = f64::from(sr) / f64::from(i16::MAX);
                sum_sq_l += fl * fl;
                sum_sq_r += fr * fr;
                stereo_diff_energy += (fl - fr) * (fl - fr);
            }

            // Sin clipping (peak <= 0.82) y con inicio/fin exactos en 0 (cero clicks/pops)
            assert!(
                peak_abs <= max_allowed_i16,
                "Pico excesivo en {}: {} > {}",
                preset.as_str(),
                peak_abs,
                max_allowed_i16
            );
            assert_eq!(
                i16::from_le_bytes([pcm[0], pcm[1]]),
                0,
                "Primer sample L debe ser 0 en {}",
                preset.as_str()
            );
            assert_eq!(
                i16::from_le_bytes([pcm[data_size - 4], pcm[data_size - 3]]),
                0,
                "Último sample L debe ser 0 en {}",
                preset.as_str()
            );

            let rms_l = (sum_sq_l / frames as f64).sqrt();
            let rms_r = (sum_sq_r / frames as f64).sqrt();
            assert!(
                rms_l > 0.05 && rms_r > 0.05,
                "Energía RMS insuficiente en {}: L={rms_l:.4}, R={rms_r:.4}",
                preset.as_str()
            );
            assert!(
                stereo_diff_energy > 1e-4,
                "Se esperaba imagen estéreo micro-detuned en {}",
                preset.as_str()
            );
        }
    }

    #[test]
    fn test_atomic_cache_generation_and_custom_fallbacks() {
        let tmp_dir = std::env::temp_dir().join(format!(
            "nimbo-sfx-test-{}-{}",
            std::process::id(),
            SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .unwrap()
                .subsec_nanos()
        ));
        let root = PathBuf::from(env!("CARGO_MANIFEST_DIR"));

        let first = ensure_all_presets_in(&tmp_dir).expect("ensure_all_presets_in must succeed");
        assert_eq!(first.items.len(), 6);
        assert_eq!(first.generated_count, 6);
        let mode = fs::metadata(&tmp_dir).unwrap().permissions().mode() & 0o777;
        assert_eq!(mode, 0o700);

        let second = ensure_all_presets_in(&tmp_dir).expect("cached second call must succeed");
        assert_eq!(second.generated_count, 0);

        // Fallback limpio de custom inexistente -> crystal (estándar) y urgent (crítico)
        let fb_std =
            resolve_sound_target_in(&root, &tmp_dir, "custom", Some("/nonexistent/nope.wav"), false)
                .unwrap();
        assert!(fb_std.fallback_used);
        assert_eq!(fb_std.resolved_id, "crystal");
        assert!(fb_std.path.ends_with("crystal.wav"));

        let fb_crit =
            resolve_sound_target_in(&root, &tmp_dir, "custom", Some(""), true).unwrap();
        assert!(fb_crit.fallback_used);
        assert_eq!(fb_crit.resolved_id, "urgent");
        assert!(fb_crit.path.ends_with("urgent.wav"));

        // Archivo custom real válido -> se resuelve directamente sin fallback
        let custom_wav = tmp_dir.join("crystal.wav");
        let ok_custom = resolve_sound_target_in(
            &root,
            &tmp_dir,
            "custom",
            Some(&custom_wav.to_string_lossy()),
            false,
        )
        .unwrap();
        assert!(!ok_custom.fallback_used);
        assert_eq!(ok_custom.resolved_id, "custom");
        assert_eq!(ok_custom.path, custom_wav);

        // Volumen 0 -> Muted sin lanzar reproductor
        let muted = play_sound_fx(&root, "crystal", 0, None, false, true).unwrap();
        assert_eq!(muted, PlayOutcome::Muted);
        assert_eq!(muted.to_json(), "{\"ok\":true,\"skipped\":\"muted\"}");

        let _ = fs::remove_dir_all(&tmp_dir);
    }
}
