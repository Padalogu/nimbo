use std::f64::consts::PI;
use std::io::{self, BufWriter, Read, Write};
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::mpsc::{self, RecvTimeoutError};
use std::time::{Duration, Instant};

const SAMPLE_RATE: f64 = 24_000.0;
const CHANNELS: usize = 2;
const FFT_SIZE: usize = 1024;
const LOW_FREQ_HZ: f64 = 45.0;
const HIGH_FREQ_HZ: f64 = 11_000.0;
const SILENCE_RMS_THRESHOLD: f64 = 0.0008; // ~ -62 dBFS
const SILENCE_HANG_MS: u64 = 380;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SpectrumCliArgs {
    pub bins: usize,
    pub fps: u64,
    pub frames: Option<u64>,
    pub raw: bool,
}

impl Default for SpectrumCliArgs {
    fn default() -> Self {
        Self {
            bins: 24,
            fps: 30,
            frames: None,
            raw: false,
        }
    }
}

pub fn parse_spectrum_args(args: &[String]) -> Result<SpectrumCliArgs, String> {
    let mut cfg = SpectrumCliArgs::default();
    let mut i = 0;
    while i < args.len() {
        let flag = args[i].as_str();
        match flag {
            "--bins" => {
                i += 1;
                let val = args
                    .get(i)
                    .ok_or_else(|| "Falta el valor después de --bins".to_string())?;
                let parsed: usize = val
                    .parse()
                    .map_err(|_| format!("Valor inválido para --bins: '{val}'"))?;
                if !(4..=64).contains(&parsed) {
                    return Err(format!(
                        "--bins fuera de rango (4..=64): {parsed}"
                    ));
                }
                cfg.bins = parsed;
            }
            "--fps" => {
                i += 1;
                let val = args
                    .get(i)
                    .ok_or_else(|| "Falta el valor después de --fps".to_string())?;
                let parsed: u64 = val
                    .parse()
                    .map_err(|_| format!("Valor inválido para --fps: '{val}'"))?;
                if !(5..=120).contains(&parsed) {
                    return Err(format!("--fps fuera de rango (5..=120): {parsed}"));
                }
                cfg.fps = parsed;
            }
            "--frames" => {
                i += 1;
                let val = args
                    .get(i)
                    .ok_or_else(|| "Falta el valor después de --frames".to_string())?;
                let parsed: u64 = val
                    .parse()
                    .map_err(|_| format!("Valor inválido para --frames: '{val}'"))?;
                if parsed == 0 {
                    return Err("--frames debe ser >= 1".to_string());
                }
                cfg.frames = Some(parsed);
            }
            "--raw" => {
                cfg.raw = true;
            }
            "--json" => {
                // La salida siempre es NDJSON estructurado; se acepta para consistencia CLI.
            }
            other => {
                return Err(format!("Argumento desconocido para spectrum: '{other}'"));
            }
        }
        i += 1;
    }
    Ok(cfg)
}

#[derive(Debug, Clone, Copy)]
struct Complex {
    re: f64,
    im: f64,
}

impl Complex {
    const ZERO: Self = Self { re: 0.0, im: 0.0 };
}

/// Procesador DSP / FFT Radix-2 sin asignaciones por frame.
pub struct SpectrumDsp {
    bins_count: usize,
    raw: bool,
    ring_mono: [f64; FFT_SIZE],
    ring_head: usize,
    hann: [f64; FFT_SIZE],
    bit_rev: [usize; FFT_SIZE],
    fft_buf: [Complex; FFT_SIZE],
    mag_buf: Vec<f64>,
    band_edges: Vec<(f64, f64, f64)>,
    smoothed_bins: Vec<f64>,
    agc_peak: f64,
    vu_l: f64,
    vu_r: f64,
    bass_ema: f64,
    last_beat_at: Option<Instant>,
    active: bool,
    silent_since: Option<Instant>,
    idle_emitted: bool,
}

#[derive(Debug, Clone)]
pub struct SpectrumFrame {
    pub active: bool,
    pub bins: Vec<f64>,
    pub vu_l: f64,
    pub vu_r: f64,
    pub bass: f64,
    pub mid: f64,
    pub high: f64,
    pub peak_db: f64,
    pub beat: bool,
}

impl SpectrumDsp {
    pub fn new(bins_count: usize, raw: bool) -> Self {
        let mut hann = [0.0_f64; FFT_SIZE];
        let denom = (FFT_SIZE - 1) as f64;
        for (i, w) in hann.iter_mut().enumerate() {
            *w = 0.5 * (1.0 - (2.0 * PI * (i as f64) / denom).cos());
        }

        let mut bit_rev = [0_usize; FFT_SIZE];
        let bits = FFT_SIZE.trailing_zeros();
        for (i, slot) in bit_rev.iter_mut().enumerate() {
            *slot = i.reverse_bits() >> (usize::BITS - bits);
        }

        let ratio = HIGH_FREQ_HZ / LOW_FREQ_HZ;
        let bin_hz = SAMPLE_RATE / (FFT_SIZE as f64);
        let max_bin = (FFT_SIZE / 2 - 1) as f64;
        let mut band_edges = Vec::with_capacity(bins_count);
        for b in 0..bins_count {
            let f_lo = LOW_FREQ_HZ * ratio.powf((b as f64) / (bins_count as f64));
            let f_hi = LOW_FREQ_HZ * ratio.powf(((b + 1) as f64) / (bins_count as f64));
            let f_mid = (f_lo * f_hi).sqrt();
            let b_lo = (f_lo / bin_hz).clamp(1.0, max_bin);
            let b_hi = (f_hi / bin_hz).clamp(b_lo, max_bin);
            let tilt = (f_mid / 400.0).powf(0.18).clamp(0.82, 1.35);
            band_edges.push((b_lo, b_hi, tilt));
        }

        Self {
            bins_count,
            raw,
            ring_mono: [0.0; FFT_SIZE],
            ring_head: 0,
            hann,
            bit_rev,
            fft_buf: [Complex::ZERO; FFT_SIZE],
            mag_buf: vec![0.0; FFT_SIZE / 2 + 1],
            band_edges,
            smoothed_bins: vec![0.0; bins_count],
            agc_peak: 0.045,
            vu_l: 0.0,
            vu_r: 0.0,
            bass_ema: 0.0,
            last_beat_at: None,
            active: false,
            silent_since: None,
            idle_emitted: true,
        }
    }

    pub fn push_stereo_interleaved(&mut self, samples: &[i16], now: Instant) -> Option<SpectrumFrame> {
        if samples.len() < 2 {
            return self.tick_silence(now);
        }

        let mut sum_sq_l = 0.0_f64;
        let mut sum_sq_r = 0.0_f64;
        let mut sum_sq_mono = 0.0_f64;
        let mut peak_mono = 0.0_f64;
        let mut frames_n = 0usize;

        for pair in samples.chunks_exact(CHANNELS) {
            let l = (pair[0] as f64) / 32768.0;
            let r = (pair[1] as f64) / 32768.0;
            let mono = 0.5 * (l + r);

            self.ring_mono[self.ring_head] = mono;
            self.ring_head = (self.ring_head + 1) & (FFT_SIZE - 1);

            sum_sq_l += l * l;
            sum_sq_r += r * r;
            sum_sq_mono += mono * mono;
            let abs_m = mono.abs();
            if abs_m > peak_mono {
                peak_mono = abs_m;
            }
            frames_n += 1;
        }

        if frames_n == 0 {
            return self.tick_silence(now);
        }

        let inv_n = 1.0 / (frames_n as f64);
        let rms_l = (sum_sq_l * inv_n).sqrt();
        let rms_r = (sum_sq_r * inv_n).sqrt();
        let rms_mono = (sum_sq_mono * inv_n).sqrt();

        if rms_mono < SILENCE_RMS_THRESHOLD && rms_l < SILENCE_RMS_THRESHOLD && rms_r < SILENCE_RMS_THRESHOLD {
            return self.tick_silence(now);
        }

        self.silent_since = None;
        self.active = true;
        self.idle_emitted = false;

        // dBFS pico + VU estéreo suavizado
        let peak_db = if peak_mono > 1e-6 {
            (20.0 * peak_mono.log10()).clamp(-60.0, 0.0)
        } else {
            -60.0
        };
        let vu_l_target = ((20.0 * (rms_l + 1e-6).log10() + 52.0) / 50.0).clamp(0.0, 1.0);
        let vu_r_target = ((20.0 * (rms_r + 1e-6).log10() + 52.0) / 50.0).clamp(0.0, 1.0);
        self.vu_l = smooth_ballistic(self.vu_l, vu_l_target, 0.62, 0.24);
        self.vu_r = smooth_ballistic(self.vu_r, vu_r_target, 0.62, 0.24);

        // Construir ventana contigua sin asignación, removiendo DC offset
        let mut mean = 0.0_f64;
        for v in self.ring_mono {
            mean += v;
        }
        mean /= FFT_SIZE as f64;

        for i in 0..FFT_SIZE {
            let idx = (self.ring_head + i) & (FFT_SIZE - 1);
            let windowed = (self.ring_mono[idx] - mean) * self.hann[i];
            self.fft_buf[self.bit_rev[i]] = Complex {
                re: windowed,
                im: 0.0,
            };
        }

        run_radix2_fft(&mut self.fft_buf);

        let scale = 2.0 / (FFT_SIZE as f64);
        for (k, slot) in self.mag_buf.iter_mut().enumerate() {
            let c = self.fft_buf[k];
            *slot = (c.re * c.re + c.im * c.im).sqrt() * scale;
        }

        // Extraer bandas logarítmicas con interpolación fraccional para subgraves
        let mut raw_bands = Vec::with_capacity(self.bins_count);
        let mut frame_max = 0.0_f64;
        for &(b_lo, b_hi, tilt) in &self.band_edges {
            let energy = sample_fractional_band(&self.mag_buf, b_lo, b_hi) * tilt;
            if energy > frame_max {
                frame_max = energy;
            }
            raw_bands.push(energy);
        }

        // Control Automático de Ganancia (AGC) con suelo para evitar amplificar ruido de fondo
        let agc_target = frame_max.max(0.035);
        if agc_target > self.agc_peak {
            self.agc_peak = self.agc_peak * 0.62 + agc_target * 0.38;
        } else {
            self.agc_peak = (self.agc_peak * 0.988 + agc_target * 0.012).max(0.035);
        }

        let norm_div = self.agc_peak.max(0.035);
        for i in 0..self.bins_count {
            let lin = (raw_bands[i] / norm_div).clamp(0.0, 1.35);
            // Compresión perceptual suave manteniendo precisión para señales puras y música
            let compressed = (lin.powf(0.72)).clamp(0.0, 1.0);
            if self.raw {
                self.smoothed_bins[i] = compressed;
            } else {
                self.smoothed_bins[i] =
                    smooth_ballistic(self.smoothed_bins[i], compressed, 0.62, 0.25);
            }
        }

        let (bass, mid, high) = compute_band_thirds(&self.smoothed_bins);
        let beat = self.detect_beat(bass, now);

        Some(SpectrumFrame {
            active: true,
            bins: self.smoothed_bins.clone(),
            vu_l: self.vu_l,
            vu_r: self.vu_r,
            bass,
            mid,
            high,
            peak_db,
            beat,
        })
    }

    pub fn tick_silence(&mut self, now: Instant) -> Option<SpectrumFrame> {
        let silent_start = *self.silent_since.get_or_insert(now);
        let in_hang = now.saturating_duration_since(silent_start) < Duration::from_millis(SILENCE_HANG_MS);

        if in_hang && self.active {
            // Decaimiento suave durante el hang window antes de suspender
            for b in &mut self.smoothed_bins {
                *b = (*b * 0.72).max(0.0);
            }
            self.vu_l *= 0.72;
            self.vu_r *= 0.72;
            let (bass, mid, high) = compute_band_thirds(&self.smoothed_bins);
            return Some(SpectrumFrame {
                active: true,
                bins: self.smoothed_bins.clone(),
                vu_l: self.vu_l,
                vu_r: self.vu_r,
                bass,
                mid,
                high,
                peak_db: -60.0,
                beat: false,
            });
        }

        let mut any_visible = self.vu_l > 0.008 || self.vu_r > 0.008;
        for b in &mut self.smoothed_bins {
            *b *= 0.65;
            if *b < 0.006 {
                *b = 0.0;
            } else {
                any_visible = true;
            }
        }
        self.vu_l = if self.vu_l < 0.006 { 0.0 } else { self.vu_l * 0.65 };
        self.vu_r = if self.vu_r < 0.006 { 0.0 } else { self.vu_r * 0.65 };
        self.bass_ema *= 0.75;

        if any_visible {
            let (bass, mid, high) = compute_band_thirds(&self.smoothed_bins);
            self.idle_emitted = false;
            return Some(SpectrumFrame {
                active: true,
                bins: self.smoothed_bins.clone(),
                vu_l: self.vu_l,
                vu_r: self.vu_r,
                bass,
                mid,
                high,
                peak_db: -60.0,
                beat: false,
            });
        }

        self.active = false;
        if !self.idle_emitted {
            self.idle_emitted = true;
            return Some(SpectrumFrame {
                active: false,
                bins: vec![0.0; self.bins_count],
                vu_l: 0.0,
                vu_r: 0.0,
                bass: 0.0,
                mid: 0.0,
                high: 0.0,
                peak_db: -60.0,
                beat: false,
            });
        }

        None
    }

    pub fn is_idle(&self) -> bool {
        !self.active && self.idle_emitted
    }

    fn detect_beat(&mut self, bass: f64, now: Instant) -> bool {
        let ema_prev = self.bass_ema;
        self.bass_ema = ema_prev * 0.86 + bass * 0.14;
        let cooldown_ok = self
            .last_beat_at
            .is_none_or(|t| now.saturating_duration_since(t) >= Duration::from_millis(180));
        if cooldown_ok && bass > 0.24 && bass > (ema_prev * 1.38 + 0.06) {
            self.last_beat_at = Some(now);
            true
        } else {
            false
        }
    }
}

fn smooth_ballistic(prev: f64, target: f64, attack: f64, decay: f64) -> f64 {
    let k = if target >= prev { attack } else { decay };
    (prev + (target - prev) * k).clamp(0.0, 1.0)
}

fn sample_fractional_band(mag: &[f64], b_lo: f64, b_hi: f64) -> f64 {
    let span = b_hi - b_lo;
    if span <= 1.0 {
        let m0 = interp_mag(mag, b_lo);
        let m1 = interp_mag(mag, 0.5 * (b_lo + b_hi));
        let m2 = interp_mag(mag, b_hi);
        return m0.max(m1).max(m2);
    }

    let start_k = b_lo.ceil() as usize;
    let end_k = (b_hi.floor() as usize).min(mag.len().saturating_sub(1));
    let mut sum_sq = interp_mag(mag, b_lo).powi(2) + interp_mag(mag, b_hi).powi(2);
    let mut count = 2usize;
    let mut peak = interp_mag(mag, b_lo).max(interp_mag(mag, b_hi));

    if start_k <= end_k {
        for &v in &mag[start_k..=end_k] {
            sum_sq += v * v;
            if v > peak {
                peak = v;
            }
            count += 1;
        }
    }

    let rms = (sum_sq / (count as f64)).sqrt();
    // Mezcla RMS + pico para conservar lectura clara de armónicos sin apagar bandas anchas agudas
    0.55 * rms + 0.45 * peak
}

fn interp_mag(mag: &[f64], pos: f64) -> f64 {
    let max_idx = mag.len().saturating_sub(1) as f64;
    let p = pos.clamp(0.0, max_idx);
    let i0 = p.floor() as usize;
    let i1 = (i0 + 1).min(mag.len().saturating_sub(1));
    let frac = p - (i0 as f64);
    mag[i0] * (1.0 - frac) + mag[i1] * frac
}

fn compute_band_thirds(bins: &[f64]) -> (f64, f64, f64) {
    let n = bins.len();
    if n == 0 {
        return (0.0, 0.0, 0.0);
    }
    let bass_end = (n / 5).max(2).min(n);
    let mid_end = ((n * 2) / 3).max(bass_end + 1).min(n);
    let bass = mean_slice(&bins[..bass_end]);
    let mid = mean_slice(&bins[bass_end..mid_end]);
    let high = if mid_end < n {
        mean_slice(&bins[mid_end..])
    } else {
        mid
    };
    (bass, mid, high)
}

fn mean_slice(s: &[f64]) -> f64 {
    if s.is_empty() {
        return 0.0;
    }
    s.iter().sum::<f64>() / (s.len() as f64)
}

fn run_radix2_fft(buf: &mut [Complex; FFT_SIZE]) {
    let mut len = 2usize;
    while len <= FFT_SIZE {
        let half = len / 2;
        let angle_step = -2.0 * PI / (len as f64);
        let wlen_re = angle_step.cos();
        let wlen_im = angle_step.sin();

        let mut i = 0usize;
        while i < FFT_SIZE {
            let mut w_re = 1.0_f64;
            let mut w_im = 0.0_f64;
            for j in 0..half {
                let u = buf[i + j];
                let v = buf[i + j + half];
                let t_re = v.re * w_re - v.im * w_im;
                let t_im = v.re * w_im + v.im * w_re;
                buf[i + j] = Complex {
                    re: u.re + t_re,
                    im: u.im + t_im,
                };
                buf[i + j + half] = Complex {
                    re: u.re - t_re,
                    im: u.im - t_im,
                };
                let next_w_re = w_re * wlen_re - w_im * wlen_im;
                let next_w_im = w_re * wlen_im + w_im * wlen_re;
                w_re = next_w_re;
                w_im = next_w_im;
            }
            i += len;
        }
        len <<= 1;
    }
}

fn format_frame_ndjson(frame: &SpectrumFrame) -> String {
    let mut out = String::with_capacity(96 + frame.bins.len() * 6);
    out.push_str("{\"active\":");
    out.push_str(if frame.active { "true" } else { "false" });
    out.push_str(",\"bins\":[");
    for (idx, v) in frame.bins.iter().enumerate() {
        if idx > 0 {
            out.push(',');
        }
        use std::fmt::Write;
        let _ = write!(&mut out, "{:.3}", v.clamp(0.0, 1.0));
    }
    {
        use std::fmt::Write;
        let _ = write!(
            &mut out,
            "],\"vu_l\":{:.3},\"vu_r\":{:.3},\"bass\":{:.3},\"mid\":{:.3},\"high\":{:.3},\"peak_db\":{:.1},\"beat\":{}}}",
            frame.vu_l.clamp(0.0, 1.0),
            frame.vu_r.clamp(0.0, 1.0),
            frame.bass.clamp(0.0, 1.0),
            frame.mid.clamp(0.0, 1.0),
            frame.high.clamp(0.0, 1.0),
            frame.peak_db.clamp(-60.0, 0.0),
            if frame.beat { "true" } else { "false" }
        );
    }
    out
}

/// Guardia RAII para subproceso de captura de PipeWire/Pulse sin procesos huérfanos.
struct CaptureGuard {
    child: Child,
    _stdin_keepalive: Option<ChildStdin>,
}

impl Drop for CaptureGuard {
    fn drop(&mut self) {
        self._stdin_keepalive.take();
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

fn spawn_audio_capture() -> Result<CaptureGuard, String> {
    if command_exists("pw-cat") {
        let script = r#"exec 3<&0
pw-cat --record --raw --format s16 --rate 24000 --channels 2 --latency 20ms -P 'stream.capture.sink=true node.passive=true node.name="nimbo-spectrum"' - </dev/null &
cap_pid=$!
(
  IFS= read -r _ <&3 || true
  kill -TERM "$cap_pid" 2>/dev/null || true
) &
watch_pid=$!
wait "$cap_pid" 2>/dev/null
rc=$?
kill "$watch_pid" 2>/dev/null || true
exit "$rc""#;
        let mut child = Command::new("sh")
            .arg("-c")
            .arg(script)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
            .map_err(|e| format!("No se pudo iniciar captura PipeWire (pw-cat): {e}"))?;
        let keepalive = child.stdin.take();
        return Ok(CaptureGuard {
            child,
            _stdin_keepalive: keepalive,
        });
    }

    if command_exists("parec") {
        let script = r#"exec 3<&0
mon_dev="@DEFAULT_MONITOR@"
if command -v pactl >/dev/null 2>&1; then
  def_sink=$(pactl get-default-sink 2>/dev/null || true)
  if [ -n "$def_sink" ]; then
    mon_dev="${def_sink}.monitor"
  fi
fi
parec --format=s16le --rate=24000 --channels=2 --latency-msec=20 --device="$mon_dev" </dev/null &
cap_pid=$!
(
  IFS= read -r _ <&3 || true
  kill -TERM "$cap_pid" 2>/dev/null || true
) &
watch_pid=$!
wait "$cap_pid" 2>/dev/null
rc=$?
kill "$watch_pid" 2>/dev/null || true
exit "$rc""#;
        let mut child = Command::new("sh")
            .arg("-c")
            .arg(script)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
            .map_err(|e| format!("No se pudo iniciar captura PulseAudio (parec): {e}"))?;
        let keepalive = child.stdin.take();
        return Ok(CaptureGuard {
            child,
            _stdin_keepalive: keepalive,
        });
    }

    Err("No se encontró 'pw-cat' ni 'parec' en PATH para capturar audio PipeWire".to_string())
}

fn command_exists(bin: &str) -> bool {
    if let Ok(path_val) = std::env::var("PATH") {
        for dir in std::env::split_paths(&path_val) {
            let candidate = dir.join(bin);
            if candidate.is_file() {
                return true;
            }
        }
    }
    false
}

pub fn run_spectrum(args: &SpectrumCliArgs) {
    let mut guard = match spawn_audio_capture() {
        Ok(g) => g,
        Err(err) => {
            eprintln!("{err}");
            std::process::exit(1);
        }
    };

    let stdout_pipe = match guard.child.stdout.take() {
        Some(p) => p,
        None => {
            eprintln!("El subproceso de captura no expuso stdout");
            std::process::exit(1);
        }
    };

    let samples_per_hop = ((SAMPLE_RATE as u64) / args.fps).clamp(160, 4800) as usize;
    let bytes_per_hop = samples_per_hop * CHANNELS * 2;
    let (tx, rx) = mpsc::sync_channel::<Vec<i16>>(4);

    let reader_handle = std::thread::spawn(move || {
        let mut reader = stdout_pipe;
        let mut raw_buf = vec![0_u8; bytes_per_hop];
        loop {
            match read_exact_or_eof(&mut reader, &mut raw_buf) {
                Ok(0) => break,
                Ok(n) => {
                    let pair_bytes = n - (n % 4);
                    if pair_bytes == 0 {
                        continue;
                    }
                    let mut samples = Vec::with_capacity(pair_bytes / 2);
                    for chunk in raw_buf[..pair_bytes].chunks_exact(2) {
                        samples.push(i16::from_le_bytes([chunk[0], chunk[1]]));
                    }
                    if tx.send(samples).is_err() {
                        break;
                    }
                }
                Err(_) => break,
            }
        }
    });

    let mut dsp = SpectrumDsp::new(args.bins, args.raw);
    let frame_dur = Duration::from_millis((1000 / args.fps).max(8));
    let recv_wait = frame_dur + Duration::from_millis(20);
    let mut out = BufWriter::new(io::stdout().lock());
    let mut emitted_frames = 0_u64;

    loop {
        if let Some(limit) = args.frames
            && emitted_frames >= limit
        {
            break;
        }

        // En reposo profundo (monitor suspendido sin datos), bloquear sin despertar hasta que vuelva PCM.
        let chunk_opt = if dsp.is_idle() {
            match rx.recv() {
                Ok(samples) => Some(samples),
                Err(_) => break,
            }
        } else {
            match rx.recv_timeout(recv_wait) {
                Ok(samples) => Some(samples),
                Err(RecvTimeoutError::Timeout) => None,
                Err(RecvTimeoutError::Disconnected) => break,
            }
        };

        let now = Instant::now();
        let frame_opt = match chunk_opt {
            Some(samples) => dsp.push_stereo_interleaved(&samples, now),
            None => dsp.tick_silence(now),
        };

        if let Some(frame) = frame_opt {
            let line = format_frame_ndjson(&frame);
            if writeln!(out, "{line}").is_err() || out.flush().is_err() {
                break;
            }
            emitted_frames += 1;
        } else if args.frames.is_some() {
            // Si --frames fue solicitado (ej. smoke test sin audio reproduciéndose), emitir estado inactivo válido.
            let line = format_frame_ndjson(&SpectrumFrame {
                active: false,
                bins: vec![0.0; args.bins],
                vu_l: 0.0,
                vu_r: 0.0,
                bass: 0.0,
                mid: 0.0,
                high: 0.0,
                peak_db: -60.0,
                beat: false,
            });
            if writeln!(out, "{line}").is_err() || out.flush().is_err() {
                break;
            }
            emitted_frames += 1;
        }
    }

    drop(rx);
    drop(guard);
    let _ = reader_handle.join();
}

fn read_exact_or_eof(reader: &mut impl Read, buf: &mut [u8]) -> io::Result<usize> {
    let mut filled = 0usize;
    while filled < buf.len() {
        match reader.read(&mut buf[filled..]) {
            Ok(0) => break,
            Ok(n) => filled += n,
            Err(e) if e.kind() == io::ErrorKind::Interrupted => continue,
            Err(e) => return Err(e),
        }
    }
    Ok(filled)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_spectrum_args_valid_and_errors() {
        let def = parse_spectrum_args(&[]).expect("default args valid");
        assert_eq!(def.bins, 24);
        assert_eq!(def.fps, 30);
        assert_eq!(def.frames, None);
        assert!(!def.raw);

        let custom = parse_spectrum_args(&[
            "--bins".into(),
            "16".into(),
            "--fps".into(),
            "60".into(),
            "--frames".into(),
            "12".into(),
            "--raw".into(),
        ])
        .expect("custom args valid");
        assert_eq!(custom.bins, 16);
        assert_eq!(custom.fps, 60);
        assert_eq!(custom.frames, Some(12));
        assert!(custom.raw);

        assert!(parse_spectrum_args(&["--bins".into()]).is_err());
        assert!(parse_spectrum_args(&["--bins".into(), "2".into()]).is_err());
        assert!(parse_spectrum_args(&["--bins".into(), "128".into()]).is_err());
        assert!(parse_spectrum_args(&["--fps".into(), "abc".into()]).is_err());
        assert!(parse_spectrum_args(&["--frames".into(), "0".into()]).is_err());
        assert!(parse_spectrum_args(&["--bogus".into()]).is_err());
    }

    #[test]
    fn test_fft_sine_frequency_localization_and_stereo_vu() {
        let mut dsp = SpectrumDsp::new(24, true);
        let t0 = Instant::now();

        // Generar señal estéreo sintética: seno puro de 1000 Hz fuerte en L y débil en R
        let total_frames = 2048usize;
        let mut samples = Vec::with_capacity(total_frames * 2);
        for n in 0..total_frames {
            let phase = 2.0 * PI * 1000.0 * (n as f64) / SAMPLE_RATE;
            let s = phase.sin();
            let l = (s * 0.75 * 32767.0).round() as i16;
            let r = (s * 0.15 * 32767.0).round() as i16;
            samples.push(l);
            samples.push(r);
        }

        let frame = dsp
            .push_stereo_interleaved(&samples, t0)
            .expect("sine signal must produce active frame");

        assert!(frame.active);
        assert!(
            frame.vu_l > frame.vu_r + 0.15,
            "Expected stereo L VU ({}) noticeably higher than R VU ({})",
            frame.vu_l,
            frame.vu_r
        );
        assert!(frame.peak_db > -20.0 && frame.peak_db < 0.0);

        // Localizar índice pico en bandas logarítmicas (45 Hz..11000 Hz -> 1000 Hz cae en banda ~13)
        let (peak_idx, peak_val) = frame
            .bins
            .iter()
            .enumerate()
            .max_by(|a, b| a.1.total_cmp(b.1))
            .expect("non-empty bins");

        assert!(
            *peak_val > 0.75,
            "Expected localized 1 kHz peak > 0.75, got {peak_val}"
        );
        assert!(
            (11..=15).contains(&peak_idx),
            "Expected 1 kHz bin index within 11..=15, got {peak_idx} (bins: {:?})",
            frame.bins
        );
        // Subgraves (banda 0) y agudos extremos (banda 23) deben permanecer muy por debajo del pico 1 kHz
        assert!(frame.bins[0] < 0.12, "Sub-bass leakage too high: {}", frame.bins[0]);
        assert!(frame.bins[23] < 0.12, "Treble leakage too high: {}", frame.bins[23]);
    }

    #[test]
    fn test_silence_decays_to_inactive() {
        let mut dsp = SpectrumDsp::new(24, false);
        let t0 = Instant::now();

        let mut tone = Vec::with_capacity(2048 * 2);
        for n in 0..2048 {
            let v = ((2.0 * PI * 120.0 * (n as f64) / SAMPLE_RATE).sin() * 0.65 * 32767.0) as i16;
            tone.push(v);
            tone.push(v);
        }
        let first = dsp
            .push_stereo_interleaved(&tone, t0)
            .expect("initial tone active");
        assert!(first.active);
        assert!(!dsp.is_idle());

        let silence = vec![0_i16; 800 * 2];
        let mut saw_inactive = false;
        let mut cur_t = t0 + Duration::from_millis(SILENCE_HANG_MS + 30);
        for _ in 0..40 {
            if let Some(frame) = dsp.push_stereo_interleaved(&silence, cur_t) {
                if !frame.active {
                    saw_inactive = true;
                    assert!(frame.bins.iter().all(|&b| b == 0.0));
                    assert_eq!(frame.vu_l, 0.0);
                    assert_eq!(frame.vu_r, 0.0);
                    break;
                }
            }
            cur_t += Duration::from_millis(33);
        }

        assert!(saw_inactive, "Expected DSP to decay and emit inactive=false frame");
        assert!(dsp.is_idle());
        // Una vez en reposo profundo, tick_silence ya no debe emitir frames redundantes
        assert!(dsp.tick_silence(cur_t + Duration::from_millis(100)).is_none());
    }
}
