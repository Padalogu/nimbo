import QtQuick

// =============================================================================
// NIMBO AUDIO SPECTRUM · Analizador FFT en tiempo real + Marea Viva Acústica
// Zero procesos propios, zero literales hexadecimales, 0% CPU en reposo/oculto.
// Modos: "compact" (Widget de Música) | "studio" (Panel de Sonido PipeWire)
// =============================================================================
Item {
    id: root

    required property var theme
    property string styleMode: "compact" // "compact" | "studio"

    property var bins: root.theme ? root.theme.audioSpectrumBins : []
    property real bassLevel: root.theme ? root.theme.audioBassLevel : 0.0
    property real midLevel: root.theme ? root.theme.audioMidLevel : 0.0
    property real highLevel: root.theme ? root.theme.audioHighLevel : 0.0
    property real vuLeft: root.theme ? root.theme.audioVuLeft : 0.0
    property real vuRight: root.theme ? root.theme.audioVuRight : 0.0
    property bool streamActive: root.theme ? root.theme.audioSpectrumActive : false
    property bool mutedState: root.theme ? root.theme.audioMuted : false
    property int barCount: 24
    property real peakHoldSec: 0.72

    property var _displayBins: []
    property var _peakHold: []
    property var _peakAge: []
    property real _wavePhase: 0.0
    property real _smoothBass: 0.0
    property bool _animating: false

    function _ensureArrays() {
        const n = Math.max(4, root.barCount);
        if (_displayBins.length === n && _peakHold.length === n && _peakAge.length === n) {
            return;
        }
        const db = [];
        const ph = [];
        const pa = [];
        for (let i = 0; i < n; i++) {
            db.push(i < _displayBins.length ? _displayBins[i] : 0.0);
            ph.push(i < _peakHold.length ? _peakHold[i] : 0.0);
            pa.push(i < _peakAge.length ? _peakAge[i] : 0.0);
        }
        _displayBins = db;
        _peakHold = ph;
        _peakAge = pa;
    }

    function _rgba(c, alpha) {
        if (!c) return "rgba(255,255,255," + Math.max(0, Math.min(1, alpha)).toFixed(3) + ")";
        const r = Math.round(c.r * 255);
        const g = Math.round(c.g * 255);
        const b = Math.round(c.b * 255);
        return "rgba(" + r + "," + g + "," + b + "," + Math.max(0.0, Math.min(1.0, alpha)).toFixed(3) + ")";
    }

    function _traceBarPath(ctx, x, y, w, h, rTop) {
        const r = Math.min(rTop, w * 0.5, h * 0.5);
        const rBot = Math.min(1.2, r * 0.4, h * 0.25);
        ctx.beginPath();
        ctx.moveTo(x + r, y);
        ctx.lineTo(x + w - r, y);
        ctx.quadraticCurveTo(x + w, y, x + w, y + r);
        ctx.lineTo(x + w, y + h - rBot);
        ctx.quadraticCurveTo(x + w, y + h, x + w - rBot, y + h);
        ctx.lineTo(x + rBot, y + h);
        ctx.quadraticCurveTo(x, y + h, x, y + h - rBot);
        ctx.lineTo(x, y + r);
        ctx.quadraticCurveTo(x, y, x + r, y);
        ctx.closePath();
    }

    function _traceEnvelope(ctx, pts) {
        if (pts.length < 2) return;
        ctx.moveTo(pts[0].x, pts[0].y);
        for (let i = 0; i < pts.length - 1; i++) {
            const p0 = pts[i];
            const p1 = pts[i + 1];
            const mx = 0.5 * (p0.x + p1.x);
            const my = 0.5 * (p0.y + p1.y);
            ctx.quadraticCurveTo(p0.x, p0.y, mx, my);
        }
        const last = pts[pts.length - 1];
        ctx.lineTo(last.x, last.y);
    }

    function _kickAnimation() {
        _ensureArrays();
        if (!root.visible) return;
        if ((root.streamActive && !root.mutedState) || root._animating) {
            root._animating = true;
        }
        spectrumCanvas.requestPaint();
    }

    Component.onCompleted: {
        _ensureArrays();
        spectrumCanvas.requestPaint();
    }

    onVisibleChanged: {
        if (root.visible) {
            _kickAnimation();
        } else {
            root._animating = false;
        }
    }

    onBinsChanged: _kickAnimation()
    onStreamActiveChanged: _kickAnimation()
    onMutedStateChanged: _kickAnimation()
    onStyleModeChanged: spectrumCanvas.requestPaint()

    Connections {
        target: root.theme
        function onAccentChanged() { spectrumCanvas.requestPaint(); }
        function onTextPrimaryChanged() { spectrumCanvas.requestPaint(); }
    }

    Timer {
        id: animTimer
        interval: 33
        repeat: true
        running: root.visible && ((root.streamActive && !root.mutedState) || root._animating)
        onTriggered: {
            root._ensureArrays();
            const n = Math.max(4, root.barCount);
            const dt = 0.033;
            const liveInput = root.streamActive && !root.mutedState;
            const src = root.bins || [];

            const targetBass = liveInput ? Math.max(0.0, Math.min(1.0, Number(root.bassLevel) || 0.0)) : 0.0;
            root._smoothBass = root._smoothBass + (targetBass - root._smoothBass) * (targetBass >= root._smoothBass ? 0.50 : 0.22);
            root._wavePhase = (root._wavePhase + 0.14 + root._smoothBass * 0.24) % (Math.PI * 200.0);

            const db = root._displayBins.slice();
            const ph = root._peakHold.slice();
            const pa = root._peakAge.slice();
            let anyMotion = false;

            for (let i = 0; i < n; i++) {
                const target = (liveInput && i < src.length)
                    ? Math.max(0.0, Math.min(1.0, Number(src[i]) || 0.0))
                    : 0.0;
                const k = target >= db[i] ? 0.62 : 0.25;
                let nextVal = db[i] + (target - db[i]) * k;
                if (nextVal < 0.004 && target <= 0.004) nextVal = 0.0;
                db[i] = nextVal;

                if (nextVal >= ph[i]) {
                    ph[i] = nextVal;
                    pa[i] = 0.0;
                } else {
                    pa[i] += dt;
                    if (pa[i] >= root.peakHoldSec) {
                        ph[i] = Math.max(nextVal, ph[i] - 0.95 * dt);
                    }
                }
                if (ph[i] < 0.004 && nextVal <= 0.004) ph[i] = 0.0;

                if (db[i] > 0.004 || ph[i] > 0.004 || target > 0.004) {
                    anyMotion = true;
                }
            }

            root._displayBins = db;
            root._peakHold = ph;
            root._peakAge = pa;
            root._animating = liveInput || anyMotion;
            spectrumCanvas.requestPaint();
        }
    }

    Canvas {
        id: spectrumCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            if (!ctx || w <= 2 || h <= 2 || !root.theme) return;

            ctx.clearRect(0, 0, w, h);
            root._ensureArrays();

            const isStudio = root.styleMode === "studio";
            const n = Math.max(4, root.barCount);
            const padX = isStudio ? 4.0 : 2.0;
            const topPad = isStudio ? 5.0 : 3.0;
            const bottomPad = isStudio ? 4.0 : 3.0;
            const usableW = Math.max(10.0, w - padX * 2.0);
            const baseY = h - bottomPad;
            const maxBarH = Math.max(6.0, baseY - topPad);

            const slotW = usableW / n;
            const barW = Math.max(2.0, Math.min(slotW * (isStudio ? 0.64 : 0.60), isStudio ? 12.0 : 8.0));
            const xOffset = padX + 0.5 * (slotW - barW);
            const barRadius = Math.min(barW * 0.46, isStudio ? 3.5 : 2.8);

            const accent = root.theme.accent;
            const accentLight = root.theme.accentLight;
            const textPri = root.theme.textPrimary;
            const textMuted = root.theme.textMuted;

            // Línea de referencia inferior limpia
            ctx.strokeStyle = root._rgba(textMuted, isStudio ? 0.22 : 0.16);
            ctx.lineWidth = 1.0;
            ctx.beginPath();
            ctx.moveTo(padX, baseY + 0.5);
            ctx.lineTo(w - padX, baseY + 0.5);
            ctx.stroke();

            let activeEnergy = false;
            const db = root._displayBins;
            const ph = root._peakHold;
            for (let i = 0; i < n; i++) {
                if (db[i] > 0.005 || ph[i] > 0.005) {
                    activeEnergy = true;
                    break;
                }
            }

            if (!activeEnergy || root.mutedState) {
                // Reposo tranquilo: onda tenue + micro-nodos inactivos
                ctx.strokeStyle = root._rgba(accent, root.mutedState ? 0.14 : 0.26);
                ctx.lineWidth = 1.25;
                ctx.beginPath();
                const steps = 28;
                for (let s = 0; s <= steps; s++) {
                    const t = s / steps;
                    const px = padX + t * usableW;
                    const py = baseY - 2.5 - Math.sin(t * Math.PI * 2.5) * 1.1;
                    if (s === 0) ctx.moveTo(px, py);
                    else ctx.lineTo(px, py);
                }
                ctx.stroke();

                ctx.fillStyle = root._rgba(textMuted, 0.22);
                for (let i = 0; i < n; i++) {
                    const bx = xOffset + i * slotW;
                    root._traceBarPath(ctx, bx, baseY - 2.0, barW, 2.0, 1.0);
                    ctx.fill();
                }
                return;
            }

            // Envolvente Marea Viva líquida detrás de las barras
            const envPts = [];
            for (let i = 0; i < n; i++) {
                const t = i / Math.max(1, n - 1);
                const cx = xOffset + i * slotW + barW * 0.5;
                const val = Math.max(0.0, Math.min(1.0, db[i]));
                const ripple = Math.sin(root._wavePhase + t * Math.PI * 3.2) * (1.2 + root._smoothBass * 2.2);
                const cy = Math.max(topPad, Math.min(baseY - 1.5, baseY - val * maxBarH + ripple * (0.28 + val * 0.72)));
                envPts.push({ x: cx, y: cy });
            }

            const waveGrad = ctx.createLinearGradient(0, topPad, 0, baseY);
            waveGrad.addColorStop(0.0, root._rgba(accentLight, isStudio ? 0.26 : 0.22));
            waveGrad.addColorStop(1.0, root._rgba(accent, 0.01));

            ctx.beginPath();
            root._traceEnvelope(ctx, envPts);
            ctx.lineTo(envPts[envPts.length - 1].x, baseY);
            ctx.lineTo(envPts[0].x, baseY);
            ctx.closePath();
            ctx.fillStyle = waveGrad;
            ctx.fill();

            ctx.beginPath();
            root._traceEnvelope(ctx, envPts);
            ctx.strokeStyle = root._rgba(accentLight, isStudio ? 0.62 : 0.50);
            ctx.lineWidth = isStudio ? 1.5 : 1.25;
            ctx.stroke();

            // Barras armónicas con degradado vertical + peak-hold
            const barGrad = ctx.createLinearGradient(0, topPad, 0, baseY);
            barGrad.addColorStop(0.0, root._rgba(textPri, 0.94));
            barGrad.addColorStop(0.24, root._rgba(accentLight, 0.96));
            barGrad.addColorStop(1.0, root._rgba(accent, 0.72));

            for (let i = 0; i < n; i++) {
                const val = Math.max(0.0, Math.min(1.0, db[i]));
                const bh = Math.max(2.0, val * maxBarH);
                const bx = xOffset + i * slotW;
                const by = baseY - bh;

                ctx.fillStyle = barGrad;
                root._traceBarPath(ctx, bx, by, barW, bh, barRadius);
                ctx.fill();

                // Crest cap (peak-hold)
                const pk = Math.max(val, Math.min(1.0, ph[i]));
                if (pk > 0.04) {
                    const capH = isStudio ? 2.0 : 1.5;
                    const capY = Math.max(topPad, Math.min(baseY - capH, baseY - pk * maxBarH - capH * 0.5));
                    ctx.fillStyle = root._rgba(textPri, isStudio ? 0.88 : 0.72);
                    root._traceBarPath(ctx, bx, capY, barW, capH, 1.0);
                    ctx.fill();
                }
            }
        }
    }
}
