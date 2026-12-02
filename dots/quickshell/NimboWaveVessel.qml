import QtQuick

// =============================================================================
// NIMBO WAVE VESSEL · MOTOR COMPARTIDO DE CONTORNO LÍQUIDO «MAREA VIVA»
// Superficie reactiva reutilizable para tarjetas ("card") y barras ("bar_*"):
// - Cráter cóncavo paramétrico + resortes 1D acoplados + ondas interiores
// - Seguimiento pasivo de puntero y bordes (HoverHandler) y teclado (Window.activeFocusItem)
// - Reposo estricto 0% CPU cuando continuousBreathing === false y la energía decae
// - Cero literales de color hexadecimales (exclusivamente theme.* y Qt.rgba)
// =============================================================================
Item {
    id: vesselRoot

    required property var theme
    property bool vesselActive: visible
    property bool continuousBreathing: true
    property bool autoTrackWindowFocusText: true
    property string mode: "card" // "card" | "bar_bottom" | "bar_top" | "bar_left" | "bar_right"
    property real edgeOffset: 0.0
    property real cornerRadius: 24.0
    property bool hasCrater: true
    property real notchCenter: (mode === "bar_left" || mode === "bar_right") ? height * 0.5 : width * 0.5
    property real cradleDepth: 1.0
    property real maxCraterDepth: 32.0
    property real craterHalfSpan: 54.0
    property color fillColor: theme ? theme.surfaceBar : "transparent"
    property color strokeColor: theme ? theme.borderSubtle : "transparent"
    property color accentColor: theme ? theme.accent : "transparent"
    property real strokeWidth: 1.15
    property real waveAmplitudeScale: 1.0
    property bool highlightEdge: false
    property bool dangerState: false
    property real sideBleed: 0.0

    readonly property real topBleed: (mode === "card")
        ? Math.max(sideBleed, Math.ceil(Math.max(0.0, 16.0 - edgeOffset)))
        : 0.0

    readonly property int nodeCount: (mode === "card") ? 160 : 64
    readonly property var focusedInput: autoTrackWindowFocusText ? Window.activeFocusItem : null
    readonly property bool hasTextFocus: Boolean(focusedInput && typeof focusedInput.text === "string")

    property bool hasKineticEnergy: false
    property real hoverMix: 0.0
    property var ripples: []

    property int _trackedTextLen: 0
    property int _impulseEpoch: 0
    property real _wavePhase: 0.0
    property real _pointerX: -9999.0
    property real _pointerY: -9999.0
    property real _lastPointerX: -9999.0
    property real _lastPointerY: -9999.0
    property double _lastWakeMs: 0.0
    property real _prevNotchCenter: -9999.0
    property bool _simInitialized: false
    property var _shoreDisp: []
    property var _shoreVel: []

    property real _edgeProxTop: 0.0
    property real _edgeProxRight: 0.0
    property real _edgeProxBottom: 0.0
    property real _edgeProxLeft: 0.0
    property real _hoverFocusX: 0.5
    property real _hoverFocusY: 0.5
    property real _peakMotion: 0.0

    function _clamp01(val) {
        return Math.max(0.0, Math.min(1.0, val));
    }

    function _clamp(val, lo, hi) {
        return Math.max(lo, Math.min(hi, val));
    }

    function _edgeProxFalloff(dist, range) {
        if (dist >= range || range <= 0.0) return 0.0;
        const m = 1.0 - dist / range;
        return Math.pow(m, 1.45);
    }

    function _cardCoastInset() {
        if (mode !== "card" || sideBleed >= 6.0) return 0.0;
        const availH = Math.max(0.0, height - edgeOffset);
        return Math.min(5.0, Math.max(0.0, Math.min(width, availH) * 0.04));
    }

    function _effectiveCornerRadius() {
        if (mode !== "card") return 0.0;
        const inset = _cardCoastInset();
        const effW = Math.max(2.0, width - 2.0 * inset);
        const effH = Math.max(2.0, (height - inset) - edgeOffset);
        const maxR = Math.max(0.0, Math.min(effW * 0.5 - 1.0, effH * 0.5 - 1.0));
        return Math.max(0.0, Math.min(cornerRadius, maxR));
    }

    function _cardNodeGeometry(idx, W, H) {
        const inset = _cardCoastInset();
        const leftX = inset;
        const rightX = W - inset;
        const topY = edgeOffset;
        const botY = H - inset;
        const R = _effectiveCornerRadius();
        const spanX = Math.max(4.0, (rightX - R) - (leftX + R));
        const spanY = Math.max(4.0, (botY - R) - (topY + R));

        if (idx < 48) {
            const u = idx / 47.0;
            return { x: (leftX + R) + u * spanX, y: topY, outX: 0.0, outY: -1.0 };
        }
        if (idx < 80) {
            const u = (idx - 48) / 31.0;
            return { x: rightX, y: (topY + R) + u * spanY, outX: 1.0, outY: 0.0 };
        }
        if (idx < 128) {
            const u = (idx - 80) / 47.0;
            return { x: (rightX - R) - u * spanX, y: botY, outX: 0.0, outY: 1.0 };
        }
        const u = (idx - 128) / 31.0;
        return { x: leftX, y: (botY - R) - u * spanY, outX: -1.0, outY: 0.0 };
    }

    function _shoreMetrics() {
        if (mode === "bar_left") {
            return {
                vertical: true,
                start: 0.0,
                span: Math.max(10.0, height),
                fixedCoord: edgeOffset,
                outX: 1.0,
                outY: 0.0
            };
        }
        if (mode === "bar_right") {
            return {
                vertical: true,
                start: 0.0,
                span: Math.max(10.0, height),
                fixedCoord: edgeOffset,
                outX: -1.0,
                outY: 0.0
            };
        }
        if (mode === "bar_top") {
            return {
                vertical: false,
                start: 0.0,
                span: Math.max(10.0, width),
                fixedCoord: edgeOffset,
                outX: 0.0,
                outY: 1.0
            };
        }
        if (mode === "bar_bottom") {
            return {
                vertical: false,
                start: 0.0,
                span: Math.max(10.0, width),
                fixedCoord: edgeOffset,
                outX: 0.0,
                outY: -1.0
            };
        }
        const inset = _cardCoastInset();
        const r = _effectiveCornerRadius();
        const startX = inset + r;
        return {
            vertical: false,
            start: startX,
            span: Math.max(10.0, width - 2.0 * startX),
            fixedCoord: edgeOffset,
            outX: 0.0,
            outY: -1.0
        };
    }

    function _initWaveSim(forceReset) {
        const count = nodeCount;
        if (!forceReset && _simInitialized && _shoreDisp.length === count && _shoreVel.length === count) {
            return;
        }
        const d = new Array(count);
        const v = new Array(count);
        for (let i = 0; i < count; i++) {
            d[i] = 0.0;
            v[i] = 0.0;
        }
        _shoreDisp = d;
        _shoreVel = v;
        _simInitialized = true;
    }

    function _resetKineticState() {
        _initWaveSim(true);
        ripples = [];
        hoverMix = 0.0;
        _edgeProxTop = 0.0;
        _edgeProxRight = 0.0;
        _edgeProxBottom = 0.0;
        _edgeProxLeft = 0.0;
        _peakMotion = 0.0;
        hasKineticEnergy = false;
        _pointerX = -9999.0;
        _pointerY = -9999.0;
        _lastPointerX = -9999.0;
        _lastPointerY = -9999.0;
    }

    function _addRipple(rx, ry, maxR, startAlpha, speed, danger) {
        const next = ripples.slice();
        while (next.length >= 6) {
            next.shift();
        }
        const clampedAlpha = Math.min(0.18, Math.max(0.0, startAlpha));
        if (clampedAlpha <= 0.005) return;

        if (width > 2.0 && height > 2.0) {
            next.push({
                x: rx,
                y: ry,
                r: 10.0,
                maxR: Math.max(48.0, maxR),
                alpha: clampedAlpha,
                speed: speed,
                danger: Boolean(danger)
            });
        } else {
            next.push({
                normX: 0.5,
                normY: (mode === "card") ? 0.25 : 0.5,
                r: 10.0,
                maxR: 260.0,
                alpha: clampedAlpha,
                speed: speed,
                danger: Boolean(danger)
            });
        }
        ripples = next;
    }

    function _interiorAnchor(posAlongShore) {
        const W = width;
        const H = height;
        if (mode === "bar_left") {
            return {
                x: Math.max(8.0, edgeOffset * 0.5),
                y: _clamp(posAlongShore, 8.0, Math.max(8.0, H - 8.0))
            };
        }
        if (mode === "bar_right") {
            return {
                x: Math.min(Math.max(8.0, W - 8.0), edgeOffset + Math.max(8.0, (W - edgeOffset) * 0.5)),
                y: _clamp(posAlongShore, 8.0, Math.max(8.0, H - 8.0))
            };
        }
        if (mode === "bar_top") {
            return {
                x: _clamp(posAlongShore, 8.0, Math.max(8.0, W - 8.0)),
                y: Math.max(8.0, edgeOffset * 0.5)
            };
        }
        if (mode === "bar_bottom") {
            return {
                x: _clamp(posAlongShore, 8.0, Math.max(8.0, W - 8.0)),
                y: Math.min(Math.max(8.0, H - 8.0), edgeOffset + Math.max(8.0, (H - edgeOffset) * 0.5))
            };
        }
        const bodyCenterY = edgeOffset + Math.max(24.0, (H - edgeOffset) * 0.28);
        return {
            x: _clamp(posAlongShore, 16.0, Math.max(16.0, W - 16.0)),
            y: _clamp(bodyCenterY, edgeOffset + 16.0, Math.max(edgeOffset + 16.0, H - 16.0))
        };
    }

    function _injectSegBell(velArr, startIdx, segLen, fracCenter, halfNodes, amp) {
        const centerLocal = fracCenter * (segLen - 1);
        for (let k = 0; k < segLen; k++) {
            const d = Math.abs(k - centerLocal);
            if (d < halfNodes) {
                const f = 0.5 * (1.0 + Math.cos(Math.PI * d / halfNodes));
                velArr[startIdx + k] += amp * f * f;
            }
        }
    }

    function _injectPointerWake(px, py, vx, vy) {
        if (!vesselActive || width <= 2.0 || height <= 2.0) return;
        _initWaveSim(false);
        const speed = Math.hypot(vx, vy);
        if (speed < 0.4) return;

        const N = nodeCount;
        const vel = _shoreVel.slice();
        const wakeRadius = (mode === "card") ? 155.0 : 180.0;
        const boost = Math.min(4.6, speed * 0.11);

        if (mode === "card") {
            for (let i = 0; i < N; i++) {
                const pt = _cardNodeGeometry(i, width, height);
                const dist = Math.hypot(px - pt.x, py - pt.y);
                if (dist < wakeRadius) {
                    const falloff = 1.0 - dist / wakeRadius;
                    const dot = (vx * pt.outX + vy * pt.outY) / Math.max(1.0, speed);
                    const edgePull = 0.32 + 0.55 * dot + 0.45 * Math.abs(dot);
                    vel[i] += boost * falloff * falloff * edgePull;
                }
            }
        } else {
            const m = _shoreMetrics();
            for (let i = 0; i < N; i++) {
                const u = i / Math.max(1, N - 1);
                const nx = m.vertical ? m.fixedCoord : (m.start + u * m.span);
                const ny = m.vertical ? (m.start + u * m.span) : m.fixedCoord;
                const dist = Math.hypot(px - nx, py - ny);
                if (dist < wakeRadius) {
                    const falloff = 1.0 - dist / wakeRadius;
                    const dot = (vx * m.outX + vy * m.outY) / Math.max(1.0, speed);
                    const edgePull = 0.35 + Math.abs(dot) * 0.85;
                    vel[i] += boost * falloff * falloff * edgePull;
                }
            }
        }
        _shoreVel = vel;

        const nowMs = Date.now();
        if (speed > 18.0 && (nowMs - _lastWakeMs) > 120.0) {
            _lastWakeMs = nowMs;
            const wakeMaxR = Math.max(130.0, Math.min(width, height) * 0.45);
            const wakeAlpha = Math.min(0.18, Math.max(0.06, speed * 0.0035));
            _addRipple(px, py, wakeMaxR, wakeAlpha, 3.8, dangerState);
        }

        hasKineticEnergy = true;
    }

    function _injectNotchWake(cx, dn) {
        if (!vesselActive) return;
        _initWaveSim(false);
        const N = nodeCount;
        const vel = _shoreVel.slice();
        const m = _shoreMetrics();
        const uNotch = _clamp01((cx - m.start) / m.span);
        const dir = (dn >= 0.0) ? 1.0 : -1.0;
        const mag = Math.min(3.4, Math.abs(dn) * 0.13);

        if (mode === "card") {
            const topCount = 48;
            const centerIdx = uNotch * (topCount - 1);
            const halfW = 8;
            const halfN = N * 0.5;
            for (let i = 0; i < N; i++) {
                let rawD = i - centerIdx;
                if (rawD > halfN) rawD -= N;
                if (rawD < -halfN) rawD += N;
                const dist = Math.abs(rawD);
                if (dist < halfW) {
                    const f = 0.5 * (1.0 + Math.cos(Math.PI * dist / halfW));
                    const rel = rawD / halfW;
                    vel[i] += mag * f * (0.78 + 0.42 * rel * dir);
                }
            }
        } else {
            const centerIdx = uNotch * (N - 1);
            const halfW = Math.max(5, Math.round(N * 0.14));
            for (let i = 0; i < N; i++) {
                const dist = Math.abs(i - centerIdx);
                if (dist < halfW) {
                    const f = 0.5 * (1.0 + Math.cos(Math.PI * dist / halfW));
                    const rel = (i - centerIdx) / halfW;
                    vel[i] += mag * f * (0.78 + 0.42 * rel * dir);
                }
            }
        }

        _shoreVel = vel;
        hasKineticEnergy = true;
    }

    function requestPaint() {
        vesselCanvas.requestPaint();
    }

    function triggerImpulse(kind, intensity) {
        const knd = String(kind || "char");
        const scale = (intensity === undefined || intensity === null || isNaN(Number(intensity)))
            ? 1.0
            : Math.max(0.0, Number(intensity));
        if (scale <= 0.001) return;

        _initWaveSim(false);
        _impulseEpoch += 1;

        const N = nodeCount;
        const vel = _shoreVel.slice();
        const m = _shoreMetrics();
        const uNotch = _clamp01((notchCenter - m.start) / m.span);
        const W = width;
        const H = height;

        if (mode === "card") {
            const segs = [
                { s: 0, l: 48, mul: 4.0 },
                { s: 48, l: 32, mul: 3.1 },
                { s: 80, l: 48, mul: 2.9 },
                { s: 128, l: 32, mul: 3.1 }
            ];
            if (knd === "submit") {
                for (let g = 0; g < segs.length; g++) {
                    const seg = segs[g];
                    for (let k = 0; k < seg.l; k++) {
                        const lu = k / (seg.l - 1);
                        vel[seg.s + k] += (Math.sin(lu * Math.PI) + 0.32 * Math.sin(lu * Math.PI * 3.0)) * seg.mul * scale;
                    }
                }
                const pt = _interiorAnchor(m.start + uNotch * m.span);
                _addRipple(pt.x, pt.y, Math.max(220.0, Math.max(W, H) * 0.55), Math.min(0.18, 0.17 * scale), 6.2, false);
            } else if (knd === "tab") {
                const centerIdx = uNotch * 47.0;
                const halfW = 11;
                for (let k = 0; k < 48; k++) {
                    const lu = k / 47.0;
                    const d = Math.abs(k - centerIdx);
                    const bell = (d < halfW)
                        ? Math.pow(0.5 * (1.0 + Math.cos(Math.PI * d / halfW)), 1.4)
                        : 0.0;
                    vel[k] += (3.6 * bell + 0.9 * Math.sin(lu * Math.PI * 2.0) * Math.sin(lu * Math.PI)) * scale;
                }
                for (let g = 1; g < segs.length; g++) {
                    const seg = segs[g];
                    for (let k = 0; k < seg.l; k++) {
                        const lu = k / (seg.l - 1);
                        vel[seg.s + k] += 2.1 * Math.sin(lu * Math.PI) * (0.65 + 0.35 * Math.cos(lu * Math.PI * 2.0)) * scale;
                    }
                }
                const pt = _interiorAnchor(m.start + uNotch * m.span);
                _addRipple(pt.x, pt.y, Math.max(180.0, Math.min(W, H) * 0.52), Math.min(0.18, 0.15 * scale), 5.0, false);
            } else if (knd === "error") {
                for (let g = 0; g < segs.length; g++) {
                    const seg = segs[g];
                    for (let k = 0; k < seg.l; k++) {
                        const lu = k / (seg.l - 1);
                        const env = 0.35 + 0.65 * Math.sin(lu * Math.PI);
                        vel[seg.s + k] += Math.sin(lu * Math.PI * 5.0) * 4.4 * env * scale;
                    }
                }
                const pt = _interiorAnchor(m.start + uNotch * m.span);
                _addRipple(pt.x, pt.y, Math.max(240.0, Math.max(W, H) * 0.60), Math.min(0.18, 0.18 * Math.max(0.75, scale)), 6.6, true);
            } else {
                const isBack = (knd === "backspace");
                const sgn = isBack ? -0.88 : 1.0;
                const seedFrac = ((_trackedTextLen * 7 + _impulseEpoch * 11) % 37) / 36.0;
                const anchorFrac = 0.12 + 0.76 * seedFrac;
                _injectSegBell(vel, 0, 48, anchorFrac, 7, 3.6 * sgn * scale);
                _injectSegBell(vel, 48, 32, 0.18 + 0.64 * ((seedFrac + 0.31) % 1.0), 6, 2.5 * sgn * scale);
                _injectSegBell(vel, 80, 48, 0.15 + 0.70 * (1.0 - anchorFrac), 7, 2.2 * sgn * scale);
                _injectSegBell(vel, 128, 32, 0.18 + 0.64 * ((seedFrac + 0.67) % 1.0), 6, 2.5 * sgn * scale);
                const pt = _interiorAnchor(m.start + anchorFrac * m.span);
                _addRipple(
                    pt.x,
                    pt.y,
                    Math.max(isBack ? 130.0 : 140.0, Math.min(W, H) * (isBack ? 0.42 : 0.48)),
                    Math.min(0.18, (isBack ? 0.12 : 0.14) * scale),
                    isBack ? 4.0 : 4.6,
                    false
                );
            }
        } else if (knd === "backspace") {
            const seedFrac = ((_trackedTextLen * 7 + _impulseEpoch * 11) % 37) / 36.0;
            const anchorIdx = Math.round((0.12 + 0.76 * seedFrac) * (N - 1));
            const halfW = Math.max(4, Math.round(N * 0.14));
            for (let j = 0; j < N; j++) {
                const d = Math.abs(j - anchorIdx);
                if (d < halfW) {
                    const f = 0.5 * (1.0 + Math.cos(Math.PI * d / halfW));
                    vel[j] -= 3.2 * scale * f * f;
                }
            }
            const posAlong = m.start + (anchorIdx / Math.max(1, N - 1)) * m.span;
            const pt = _interiorAnchor(posAlong);
            _addRipple(pt.x, pt.y, Math.max(130.0, Math.min(W, H) * 0.42), Math.min(0.18, 0.12 * scale), 4.0, false);
        } else if (knd === "submit") {
            for (let j = 0; j < N; j++) {
                const u = j / Math.max(1, N - 1);
                const arch = Math.sin(u * Math.PI);
                vel[j] += (4.4 * arch + 1.4 * Math.sin(u * Math.PI * 3.0)) * scale;
            }
            const pt = _interiorAnchor(m.start + uNotch * m.span);
            _addRipple(pt.x, pt.y, Math.max(220.0, Math.max(W, H) * 0.55), Math.min(0.18, 0.17 * scale), 6.2, false);
        } else if (knd === "tab") {
            const centerIdx = uNotch * (N - 1);
            const halfW = Math.max(6, Math.round(N * 0.24));
            for (let j = 0; j < N; j++) {
                const u = j / Math.max(1, N - 1);
                const d = Math.abs(j - centerIdx);
                const bell = (d < halfW)
                    ? Math.pow(0.5 * (1.0 + Math.cos(Math.PI * d / halfW)), 1.4)
                    : 0.0;
                vel[j] += (3.6 * bell + 0.9 * Math.sin(u * Math.PI * 2.0) * Math.sin(u * Math.PI)) * scale;
            }
            const pt = _interiorAnchor(m.start + uNotch * m.span);
            _addRipple(pt.x, pt.y, Math.max(180.0, Math.min(W, H) * 0.52), Math.min(0.18, 0.15 * scale), 5.0, false);
        } else if (knd === "error") {
            for (let j = 0; j < N; j++) {
                const u = j / Math.max(1, N - 1);
                const env = 0.35 + 0.65 * Math.sin(u * Math.PI);
                vel[j] += Math.sin(u * Math.PI * 5.0) * 4.8 * env * scale;
            }
            const pt = _interiorAnchor(m.start + uNotch * m.span);
            _addRipple(pt.x, pt.y, Math.max(240.0, Math.max(W, H) * 0.60), Math.min(0.18, 0.18 * Math.max(0.75, scale)), 6.6, true);
        } else {
            const seedFrac = ((_trackedTextLen * 7 + _impulseEpoch * 11) % 37) / 36.0;
            const anchorIdx = Math.round((0.12 + 0.76 * seedFrac) * (N - 1));
            const halfW = Math.max(4, Math.round(N * 0.14));
            for (let j = 0; j < N; j++) {
                const d = Math.abs(j - anchorIdx);
                if (d < halfW) {
                    const f = 0.5 * (1.0 + Math.cos(Math.PI * d / halfW));
                    vel[j] += 3.8 * scale * f * f;
                }
            }
            const posAlong = m.start + (anchorIdx / Math.max(1, N - 1)) * m.span;
            const pt = _interiorAnchor(posAlong);
            _addRipple(pt.x, pt.y, Math.max(140.0, Math.min(W, H) * 0.48), Math.min(0.18, 0.14 * scale), 4.6, false);
        }

        _shoreVel = vel;
        hasKineticEnergy = true;
        requestPaint();
    }

    function _stepSim() {
        if (!visible || !vesselActive) return;
        _initWaveSim(false);

        const phaseStep = dangerState ? 0.068 : ((highlightEdge || hasTextFocus) ? 0.046 : 0.032);
        _wavePhase += phaseStep;

        const W = width;
        const H = height;
        const inset = _cardCoastInset();
        const hasPtr = vesselHover.hovered && _pointerX > -4000.0 && W > 2.0 && H > 2.0;

        if (hasPtr) {
            hoverMix = hoverMix + (1.0 - hoverMix) * 0.20;
            const rangeY = Math.min(130.0, Math.max(60.0, H * 0.35));
            const rangeX = Math.min(130.0, Math.max(60.0, W * 0.30));
            const tTop = _edgeProxFalloff(Math.abs(_pointerY - edgeOffset), rangeY);
            const tRight = _edgeProxFalloff(Math.abs((W - inset) - _pointerX), rangeX);
            const tBottom = _edgeProxFalloff(Math.abs((H - inset) - _pointerY), rangeY);
            const tLeft = _edgeProxFalloff(Math.abs(_pointerX - inset), rangeX);
            _edgeProxTop += (tTop - _edgeProxTop) * 0.22;
            _edgeProxRight += (tRight - _edgeProxRight) * 0.22;
            _edgeProxBottom += (tBottom - _edgeProxBottom) * 0.22;
            _edgeProxLeft += (tLeft - _edgeProxLeft) * 0.22;
            _hoverFocusX += (_clamp01(_pointerX / Math.max(1.0, W)) - _hoverFocusX) * 0.22;
            _hoverFocusY += (_clamp01(_pointerY / Math.max(1.0, H)) - _hoverFocusY) * 0.22;
        } else {
            hoverMix *= 0.87;
            if (hoverMix < 0.005) hoverMix = 0.0;
            _edgeProxTop *= 0.85;
            _edgeProxRight *= 0.85;
            _edgeProxBottom *= 0.85;
            _edgeProxLeft *= 0.85;
        }

        const N = nodeCount;
        const d = _shoreDisp;
        const v = _shoreVel;
        const nextD = new Array(N);
        const nextV = new Array(N);
        const tension = 0.095;
        const damping = 0.885;
        const spread = 0.24;
        const isCard = (mode === "card");
        const m = isCard ? null : _shoreMetrics();
        const attractR = isCard ? 130.0 : 150.0;

        let maxAbsDisp = 0.0;
        let maxAbsVel = 0.0;

        for (let i = 0; i < N; i++) {
            const leftD = isCard ? d[(i - 1 + N) % N] : (i > 0 ? d[i - 1] : 0.0);
            const rightD = isCard ? d[(i + 1) % N] : (i < N - 1 ? d[i + 1] : 0.0);

            let targetDisp = 0.0;
            if (hasPtr) {
                if (isCard) {
                    const pt = _cardNodeGeometry(i, W, H);
                    const dist = Math.hypot(_pointerX - pt.x, _pointerY - pt.y);
                    if (dist < attractR) {
                        const f = 1.0 - dist / attractR;
                        const maxAttract = (sideBleed >= 6.0 || i < 48) ? 4.8 : 3.2;
                        targetDisp = maxAttract * f * f;
                    }
                } else {
                    const u = i / Math.max(1, N - 1);
                    const nx = m.vertical ? m.fixedCoord : (m.start + u * m.span);
                    const ny = m.vertical ? (m.start + u * m.span) : m.fixedCoord;
                    const dist = Math.hypot(_pointerX - nx, _pointerY - ny);
                    if (dist < attractR) {
                        const f = 1.0 - dist / attractR;
                        targetDisp = 5.4 * f * f;
                    }
                }
            }

            const springForce = (targetDisp - d[i]) * tension;
            const neighborForce = (leftD + rightD - 2.0 * d[i]) * spread;
            let nv = (v[i] + springForce + neighborForce) * damping;
            let nd = d[i] + nv;

            if (nd < -9.5) {
                nd = -9.5;
                if (nv < 0.0) nv *= 0.25;
            } else if (nd > 9.5) {
                nd = 9.5;
                if (nv > 0.0) nv *= 0.25;
            }

            nextD[i] = nd;
            nextV[i] = nv;
            const ad = Math.abs(nd);
            const av = Math.abs(nv);
            if (ad > maxAbsDisp) maxAbsDisp = ad;
            if (av > maxAbsVel) maxAbsVel = av;
        }

        _shoreDisp = nextD;
        _shoreVel = nextV;
        _peakMotion = Math.max(maxAbsDisp, maxAbsVel);

        if (ripples.length > 0) {
            const kept = [];
            for (let r = 0; r < ripples.length; r++) {
                const rp = ripples[r];
                const nr = rp.r + rp.speed;
                const na = rp.alpha * 0.935;
                if (na > 0.008 && nr < rp.maxR) {
                    const nextRp = {
                        r: nr,
                        maxR: rp.maxR,
                        alpha: na,
                        speed: rp.speed,
                        danger: rp.danger
                    };
                    if (rp.x !== undefined && rp.y !== undefined) {
                        nextRp.x = rp.x;
                        nextRp.y = rp.y;
                    } else {
                        nextRp.normX = rp.normX;
                        nextRp.normY = rp.normY;
                    }
                    kept.push(nextRp);
                }
            }
            ripples = kept;
        }

        if (!vesselHover.hovered && maxAbsDisp < 0.02 && maxAbsVel < 0.02 && ripples.length === 0 && hoverMix < 0.01) {
            hoverMix = 0.0;
            _edgeProxTop = 0.0;
            _edgeProxRight = 0.0;
            _edgeProxBottom = 0.0;
            _edgeProxLeft = 0.0;
            _peakMotion = 0.0;
            for (let i = 0; i < N; i++) {
                nextD[i] = 0.0;
                nextV[i] = 0.0;
            }
            _shoreDisp = nextD;
            _shoreVel = nextV;
            hasKineticEnergy = false;
        } else if (maxAbsDisp >= 0.02 || maxAbsVel >= 0.02 || ripples.length > 0 || hoverMix >= 0.01) {
            hasKineticEnergy = true;
        }

        vesselCanvas.requestPaint();
    }

    onModeChanged: {
        _initWaveSim(true);
        _prevNotchCenter = -9999.0;
        requestPaint();
    }

    onFocusedInputChanged: {
        _trackedTextLen = (focusedInput && typeof focusedInput.text === "string")
            ? focusedInput.text.length
            : 0;
        requestPaint();
    }

    onHasTextFocusChanged: requestPaint()

    onVesselActiveChanged: {
        if (vesselActive) {
            _resetKineticState();
            _prevNotchCenter = (width > 0 || height > 0) ? notchCenter : -9999.0;
            _trackedTextLen = (focusedInput && typeof focusedInput.text === "string")
                ? focusedInput.text.length
                : 0;
            triggerImpulse("tab", 0.7);
        } else {
            _resetKineticState();
        }
        requestPaint();
    }

    onNotchCenterChanged: {
        if (_prevNotchCenter > -4000.0 && vesselActive) {
            const dn = notchCenter - _prevNotchCenter;
            const absDn = Math.abs(dn);
            if (absDn > 0.4 && absDn < 400.0) {
                _injectNotchWake(notchCenter, dn);
            }
        }
        if (width > 0.0 || height > 0.0) {
            _prevNotchCenter = notchCenter;
        }
        requestPaint();
    }

    onFillColorChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onAccentColorChanged: requestPaint()
    onEdgeOffsetChanged: requestPaint()
    onCornerRadiusChanged: requestPaint()
    onHasCraterChanged: requestPaint()
    onCradleDepthChanged: requestPaint()
    onMaxCraterDepthChanged: requestPaint()
    onCraterHalfSpanChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onWaveAmplitudeScaleChanged: requestPaint()
    onDangerStateChanged: requestPaint()
    onHighlightEdgeChanged: requestPaint()
    onSideBleedChanged: requestPaint()
    onContinuousBreathingChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: {
        if (visible) {
            requestPaint();
            Qt.callLater(requestPaint);
        }
    }

    Component.onCompleted: {
        _initWaveSim(true);
        if (width > 0.0 || height > 0.0) {
            _prevNotchCenter = notchCenter;
        }
        _trackedTextLen = (focusedInput && typeof focusedInput.text === "string")
            ? focusedInput.text.length
            : 0;
        Qt.callLater(requestPaint);
    }

    HoverHandler {
        id: vesselHover
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onPointChanged: {
            const px = point.position.x;
            const py = point.position.y;
            if (vesselRoot._lastPointerX > -4000.0) {
                const vx = px - vesselRoot._lastPointerX;
                const vy = py - vesselRoot._lastPointerY;
                vesselRoot._injectPointerWake(px, py, vx, vy);
            }
            vesselRoot._lastPointerX = px;
            vesselRoot._lastPointerY = py;
            vesselRoot._pointerX = px;
            vesselRoot._pointerY = py;
        }
        onHoveredChanged: {
            if (hovered) {
                if (point && point.position) {
                    vesselRoot._pointerX = point.position.x;
                    vesselRoot._pointerY = point.position.y;
                    vesselRoot._lastPointerX = point.position.x;
                    vesselRoot._lastPointerY = point.position.y;
                }
                vesselRoot.hasKineticEnergy = true;
            } else {
                vesselRoot._pointerX = -9999.0;
                vesselRoot._pointerY = -9999.0;
                vesselRoot._lastPointerX = -9999.0;
                vesselRoot._lastPointerY = -9999.0;
            }
        }
    }

    Connections {
        target: (vesselRoot.vesselActive && vesselRoot.hasTextFocus) ? vesselRoot.focusedInput : null
        ignoreUnknownSignals: true
        function onTextChanged() {
            const item = vesselRoot.focusedInput;
            if (!item || typeof item.text !== "string") return;
            const curLen = item.text.length;
            const kind = (curLen < vesselRoot._trackedTextLen) ? "backspace" : "char";
            vesselRoot._trackedTextLen = curLen;
            vesselRoot.triggerImpulse(kind, 1.0);
        }
        function onAccepted() {
            vesselRoot.triggerImpulse("submit", 1.0);
        }
    }

    Timer {
        id: simTimer
        interval: 16
        repeat: true
        running: vesselRoot.visible && vesselRoot.vesselActive && (vesselRoot.continuousBreathing || vesselHover.hovered || vesselRoot.hasKineticEnergy)
        onTriggered: vesselRoot._stepSim()
    }

    Canvas {
        id: vesselCanvas
        x: -vesselRoot.sideBleed
        y: -vesselRoot.topBleed
        width: vesselRoot.width + vesselRoot.sideBleed * 2.0
        height: vesselRoot.height + vesselRoot.topBleed + vesselRoot.sideBleed
        antialiasing: true
        opacity: 0.999

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
        Component.onCompleted: Qt.callLater(requestPaint)

        function _sampleDisp(u) {
            const sd = vesselRoot._shoreDisp;
            const N = vesselRoot.nodeCount;
            if (!sd || sd.length !== N || N <= 0) return 0.0;
            const clampedU = Math.max(0.0, Math.min(1.0, u));
            const idxFloat = clampedU * (N - 1);
            const i0 = Math.floor(idxFloat);
            const i1 = Math.min(N - 1, i0 + 1);
            const frac = idxFloat - i0;
            return sd[i0] * (1.0 - frac) + sd[i1] * frac;
        }

        function _sampleCardEdgeDisp(edgeIdx, localU) {
            const sd = vesselRoot._shoreDisp;
            const N = vesselRoot.nodeCount;
            if (!sd || sd.length !== N || N < 160) return 0.0;
            let startIdx = 0;
            let segLen = 48;
            if (edgeIdx === 1) {
                startIdx = 48;
                segLen = 32;
            } else if (edgeIdx === 2) {
                startIdx = 80;
                segLen = 48;
            } else if (edgeIdx === 3) {
                startIdx = 128;
                segLen = 32;
            }
            const clampedU = Math.max(0.0, Math.min(1.0, localU));
            const idxFloat = clampedU * (segLen - 1);
            const i0 = Math.floor(idxFloat);
            const i1 = Math.min(segLen - 1, i0 + 1);
            const frac = idxFloat - i0;
            return sd[startIdx + i0] * (1.0 - frac) + sd[startIdx + i1] * frac;
        }

        function _evalBezierCrater(dx, halfSpan, signedDepth) {
            const adx = Math.abs(dx);
            if (adx >= halfSpan || halfSpan <= 0.5) return 0.0;
            const u = (halfSpan - adx) / halfSpan;
            const a = 30.0 / 62.0;
            const b = 1.0 - a;
            let s = u;
            for (let it = 0; it < 4; it++) {
                const omt = 1.0 - s;
                const bx = 3.0 * omt * omt * s * a + 3.0 * omt * s * s * b + s * s * s;
                const dbx = 3.0 * omt * omt * a + 6.0 * omt * s * (b - a) + 3.0 * s * s * (1.0 - b);
                if (Math.abs(dbx) < 1e-6) break;
                s = Math.max(0.0, Math.min(1.0, s - (bx - u) / dbx));
            }
            const by = s * s * (3.0 - 2.0 * s);
            return signedDepth * by;
        }

        function _buildBarSamplePositions(span, cx, halfSpan, activeCrater) {
            const pts = [0.0];
            if (!activeCrater || halfSpan <= 0.5) {
                const count = Math.max(24, Math.ceil(span / 16.0));
                for (let i = 1; i < count; i++) {
                    pts.push((i / count) * span);
                }
                pts.push(span);
                return pts;
            }
            const c0 = Math.max(0.0, cx - halfSpan);
            const c1 = Math.min(span, cx + halfSpan);
            if (c0 > 1.0) {
                const nL = Math.max(2, Math.ceil(c0 / 16.0));
                for (let i = 1; i < nL; i++) {
                    pts.push((i / nL) * c0);
                }
                pts.push(c0);
            }
            if (c1 > c0 + 1.0) {
                const nC = Math.max(16, Math.ceil((c1 - c0) / 4.0));
                for (let i = 1; i < nC; i++) {
                    pts.push(c0 + (i / nC) * (c1 - c0));
                }
                if (c1 < span - 1.0) {
                    pts.push(c1);
                }
            }
            if (span - c1 > 1.0) {
                const rem = span - c1;
                const nR = Math.max(2, Math.ceil(rem / 16.0));
                for (let i = 1; i < nR; i++) {
                    pts.push(c1 + (i / nR) * rem);
                }
            }
            pts.push(span);
            return pts;
        }

        function _clampOutwardWave(rawOff, maxOut, clampOut) {
            if (clampOut && rawOff > 0.0 && maxOut > 0.05) {
                return maxOut * Math.tanh(rawOff / maxOut);
            }
            return rawOff;
        }

        function _buildCardSidePts(cfg) {
            const steps = cfg.steps;
            const outer = new Array(steps - 1);
            const inner = new Array(steps - 1);
            for (let k = 1; k < steps; k++) {
                const v = k / steps;
                const taper = Math.pow(Math.sin(v * Math.PI), 1.15) * cfg.lenScale;
                const simDisp = _sampleCardEdgeDisp(cfg.edgeIdx, v);
                const harm = (
                    Math.sin(v * Math.PI * cfg.waves * 2.0 - cfg.phase * cfg.pMul1 + cfg.pBias1) * (1.80 + 0.75 * cfg.edgeProx) +
                    Math.cos(v * Math.PI * (cfg.waves * 3.45) + cfg.phase * cfg.pMul2 + cfg.pBias2) * 0.62
                ) * cfg.errMul * cfg.activityAmp;
                const rawOff = (simDisp + harm) * cfg.ampScale * taper;
                const off = _clampOutwardWave(rawOff, cfg.maxOut, cfg.clampOut);
                const bx = cfg.x0 + v * (cfg.x1 - cfg.x0);
                const by = cfg.y0 + v * (cfg.y1 - cfg.y0);
                outer[k - 1] = {
                    x: Math.max(cfg.minPx, Math.min(cfg.maxPx, bx + cfg.outX * off)),
                    y: Math.max(cfg.minPy, Math.min(cfg.maxPy, by + cfg.outY * off))
                };

                const oppHarm = (
                    Math.sin(v * Math.PI * cfg.waves * 2.0 + cfg.phase * cfg.pMul1 - cfg.pBias1) * 1.50 +
                    Math.cos(v * Math.PI * (cfg.waves * 3.45) - cfg.phase * cfg.pMul2 + cfg.pBias2) * 0.50
                ) * cfg.errMul * cfg.activityAmp;
                const inRawOff = (simDisp * 0.62 - oppHarm * cfg.ampScale) * taper;
                const inBx = cfg.inX0 + v * (cfg.inX1 - cfg.inX0);
                const inBy = cfg.inY0 + v * (cfg.inY1 - cfg.inY0);
                inner[k - 1] = {
                    x: Math.max(cfg.minPx, Math.min(cfg.maxPx, inBx + cfg.outX * inRawOff)),
                    y: Math.max(cfg.minPy, Math.min(cfg.maxPy, inBy + cfg.outY * inRawOff))
                };
            }
            return { outer: outer, inner: inner };
        }

        function _paintRipples(ctx, W, H, dangerCol, accentCol) {
            const rps = vesselRoot.ripples;
            for (let r = 0; r < rps.length; r++) {
                const rp = rps[r];
                const rx = (rp.x !== undefined) ? rp.x : (rp.normX * W);
                const ry = (rp.y !== undefined) ? rp.y : (rp.normY * H);
                const col = rp.danger ? dangerCol : accentCol;
                const alpha = Math.min(0.18, Math.max(0.0, rp.alpha));
                if (alpha <= 0.005) continue;
                ctx.beginPath();
                ctx.arc(rx, ry, rp.r, 0.0, Math.PI * 2.0, false);
                ctx.lineWidth = 1.1;
                ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, alpha).toString();
                ctx.stroke();
            }
        }

        function _traceCardOutline(ctx, topPts, rightPts, bottomPts, leftPts, leftX, rightX, topY, botY, R) {
            ctx.beginPath();
            ctx.moveTo(topPts[0].x, topPts[0].y);
            for (let s = 1; s < topPts.length; s++) {
                ctx.lineTo(topPts[s].x, topPts[s].y);
            }
            ctx.quadraticCurveTo(rightX, topY, rightX, topY + R);
            if (rightPts) {
                for (let k = 0; k < rightPts.length; k++) {
                    ctx.lineTo(rightPts[k].x, rightPts[k].y);
                }
            }
            ctx.lineTo(rightX, botY - R);
            ctx.quadraticCurveTo(rightX, botY, rightX - R, botY);
            if (bottomPts) {
                for (let k = 0; k < bottomPts.length; k++) {
                    ctx.lineTo(bottomPts[k].x, bottomPts[k].y);
                }
            }
            ctx.lineTo(leftX + R, botY);
            ctx.quadraticCurveTo(leftX, botY, leftX, botY - R);
            if (leftPts) {
                for (let k = 0; k < leftPts.length; k++) {
                    ctx.lineTo(leftPts[k].x, leftPts[k].y);
                }
            }
            ctx.lineTo(leftX, topY + R);
            ctx.quadraticCurveTo(leftX, topY, topPts[0].x, topPts[0].y);
            ctx.closePath();
        }

        function _paintCard(ctx, W, H, oy, fillStr, strokeStr, accentCol, dangerCol, activityAmp, phase, ampScale, errMul) {
            const inset = vesselRoot._cardCoastInset();
            const topY = vesselRoot.edgeOffset;
            const leftX = inset;
            const rightX = W - inset;
            const botY = H - inset;
            if (botY - topY <= 8.0 || rightX - leftX <= 8.0) return;

            const R = vesselRoot._effectiveCornerRadius();
            const spanX = (rightX - R) - (leftX + R);
            const spanY = (botY - R) - (topY + R);
            if (spanX <= 4.0) return;

            const ox = vesselRoot.sideBleed;
            const strokePad = vesselRoot.strokeWidth * 0.5 + 0.5;
            const minPx = -ox + strokePad;
            const maxPx = W + ox - strokePad;
            const minPy = -oy + strokePad;
            const maxPy = H + ox - strokePad;
            const clampOut = vesselRoot.sideBleed < 6.0;
            const maxOut = Math.max(0.8, inset - strokePad);

            const wavesX = Math.max(2.0, Math.min(5.0, spanX / 195.0));
            const wavesY = Math.max(1.5, Math.min(4.5, spanY / 165.0));
            const sideLenScale = Math.min(1.0, spanY / 85.0);

            const depth = vesselRoot.cradleDepth * vesselRoot.maxCraterDepth;
            const halfSpan = vesselRoot.craterHalfSpan;
            const activeCrater = vesselRoot.hasCrater && Math.abs(depth) > 0.05 && halfSpan > 0.5;
            const cx = vesselRoot.notchCenter;

            const inOff = 4.5;
            const inLeftX = leftX + inOff;
            const inRightX = rightX - inOff;
            const inTopY = topY + inOff;
            const inBotY = botY - inOff;
            const inR = Math.max(2.0, R - inOff);
            const inStartX = inLeftX + inR;
            const inEndX = inRightX - inR;
            const inSpanX = Math.max(4.0, inEndX - inStartX);
            const inStartY = inTopY + inR;
            const inEndY = inBotY - inR;

            const stepsTop = 72;
            const topPts = new Array(stepsTop + 1);
            const innerTopPts = new Array(stepsTop + 1);

            for (let s = 0; s <= stepsTop; s++) {
                const u = s / stepsTop;
                const px = (leftX + R) + u * spanX;
                const dx = px - cx;
                let craterBell = 0.0;
                let cradle = 0.0;
                if (activeCrater && Math.abs(dx) < halfSpan) {
                    const t = 0.5 * (1.0 + Math.cos(Math.PI * dx / halfSpan));
                    craterBell = Math.pow(t, 1.35);
                    const cornerEase = Math.min(1.0, Math.min(u * spanX, (1.0 - u) * spanX) / 8.0);
                    cradle = depth * craterBell * cornerEase;
                }

                const taper = Math.sin(u * Math.PI) * (1.0 - 0.60 * craterBell);
                const simDisp = _sampleCardEdgeDisp(0, u);
                const harmonic = (
                    Math.sin(u * Math.PI * wavesX * 2.0 - phase * 1.40) * (1.75 + 0.75 * vesselRoot._edgeProxTop) +
                    Math.cos(u * Math.PI * (wavesX * 3.5) + phase * 1.85) * 0.60
                ) * errMul * activityAmp;
                const waveOff = (simDisp + harmonic) * ampScale * taper;
                const py = Math.max(minPy, Math.min(botY - 6.0, topY + cradle - waveOff));
                topPts[s] = { x: px, y: py };

                const inPx = inStartX + u * inSpanX;
                const inDx = inPx - cx;
                let inBell = 0.0;
                let inCradle = 0.0;
                if (activeCrater && Math.abs(inDx) < halfSpan) {
                    const it = 0.5 * (1.0 + Math.cos(Math.PI * inDx / halfSpan));
                    inBell = Math.pow(it, 1.35);
                    const inCornerEase = Math.min(1.0, Math.min(u * inSpanX, (1.0 - u) * inSpanX) / 8.0);
                    inCradle = depth * inBell * inCornerEase;
                }
                const inTaper = Math.sin(u * Math.PI) * (1.0 - 0.60 * inBell);
                const oppHarmonic = (
                    Math.sin(u * Math.PI * wavesX * 2.0 + phase * 1.40) * 1.50 +
                    Math.cos(u * Math.PI * (wavesX * 3.5) - phase * 1.85) * 0.50
                ) * errMul * activityAmp;
                const innerY = Math.min(botY - 6.0, inTopY + inCradle - (simDisp * 0.62 - oppHarmonic * ampScale) * inTaper);
                innerTopPts[s] = { x: inPx, y: innerY };
            }

            let rightPts = null;
            let innerRightPts = null;
            let leftPts = null;
            let innerLeftPts = null;
            if (spanY > 4.0) {
                const rightRes = _buildCardSidePts({
                    steps: 48,
                    edgeIdx: 1,
                    x0: rightX,
                    y0: topY + R,
                    x1: rightX,
                    y1: botY - R,
                    inX0: inRightX,
                    inY0: inStartY,
                    inX1: inRightX,
                    inY1: inEndY,
                    outX: 1.0,
                    outY: 0.0,
                    waves: wavesY,
                    lenScale: sideLenScale,
                    edgeProx: vesselRoot._edgeProxRight,
                    pMul1: 1.32,
                    pMul2: 1.74,
                    pBias1: 0.9,
                    pBias2: 0.4,
                    phase: phase,
                    ampScale: ampScale,
                    errMul: errMul,
                    activityAmp: activityAmp,
                    maxOut: maxOut,
                    clampOut: clampOut,
                    minPx: minPx,
                    maxPx: maxPx,
                    minPy: minPy,
                    maxPy: maxPy
                });
                rightPts = rightRes.outer;
                innerRightPts = rightRes.inner;

                const leftRes = _buildCardSidePts({
                    steps: 48,
                    edgeIdx: 3,
                    x0: leftX,
                    y0: botY - R,
                    x1: leftX,
                    y1: topY + R,
                    inX0: inLeftX,
                    inY0: inEndY,
                    inX1: inLeftX,
                    inY1: inStartY,
                    outX: -1.0,
                    outY: 0.0,
                    waves: wavesY,
                    lenScale: sideLenScale,
                    edgeProx: vesselRoot._edgeProxLeft,
                    pMul1: 1.36,
                    pMul2: 1.78,
                    pBias1: 3.4,
                    pBias2: 2.2,
                    phase: phase,
                    ampScale: ampScale,
                    errMul: errMul,
                    activityAmp: activityAmp,
                    maxOut: maxOut,
                    clampOut: clampOut,
                    minPx: minPx,
                    maxPx: maxPx,
                    minPy: minPy,
                    maxPy: maxPy
                });
                leftPts = leftRes.outer;
                innerLeftPts = leftRes.inner;
            }

            const bottomRes = _buildCardSidePts({
                steps: 72,
                edgeIdx: 2,
                x0: rightX - R,
                y0: botY,
                x1: leftX + R,
                y1: botY,
                inX0: inEndX,
                inY0: inBotY,
                inX1: inStartX,
                inY1: inBotY,
                outX: 0.0,
                outY: 1.0,
                waves: wavesX,
                lenScale: 1.0,
                edgeProx: vesselRoot._edgeProxBottom,
                pMul1: 1.28,
                pMul2: 1.68,
                pBias1: 2.1,
                pBias2: 1.3,
                phase: phase,
                ampScale: ampScale,
                errMul: errMul,
                activityAmp: activityAmp,
                maxOut: maxOut,
                clampOut: clampOut,
                minPx: minPx,
                maxPx: maxPx,
                minPy: minPy,
                maxPy: maxPy
            });
            const bottomPts = bottomRes.outer;
            const innerBottomPts = bottomRes.inner;

            _traceCardOutline(ctx, topPts, rightPts, bottomPts, leftPts, leftX, rightX, topY, botY, R);
            ctx.fillStyle = fillStr;
            ctx.fill();

            ctx.save();
            _traceCardOutline(ctx, topPts, rightPts, bottomPts, leftPts, leftX, rightX, topY, botY, R);
            ctx.clip();

            _paintRipples(ctx, W, H, dangerCol, accentCol);

            if ((vesselRoot.continuousBreathing || activityAmp > 0.01)
                    && (inRightX - inLeftX) > 12.0
                    && (inBotY - inTopY) > 12.0
                    && inSpanX > 4.0) {
                const lineAlpha = vesselRoot.dangerState
                    ? 0.26
                    : ((vesselRoot.hasTextFocus || vesselRoot.highlightEdge)
                        ? 0.28
                        : (0.14 + 0.10 * activityAmp));
                _traceCardOutline(ctx, innerTopPts, innerRightPts, innerBottomPts, innerLeftPts, inLeftX, inRightX, inTopY, inBotY, inR);
                ctx.lineWidth = 1.0;
                ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, lineAlpha).toString();
                ctx.stroke();
            }

            ctx.restore();

            _traceCardOutline(ctx, topPts, rightPts, bottomPts, leftPts, leftX, rightX, topY, botY, R);
            ctx.lineWidth = vesselRoot.strokeWidth;
            ctx.strokeStyle = strokeStr;
            ctx.stroke();
        }

        function _paintBar(ctx, W, H, fillStr, strokeStr, accentCol, dangerCol, activityAmp, phase, ampScale, errMul) {
            const m = vesselRoot.mode;
            const isVertical = (m === "bar_left" || m === "bar_right");
            const span = isVertical ? H : W;
            const edge = vesselRoot.edgeOffset;
            const halfSpan = vesselRoot.craterHalfSpan;
            const rawDepth = vesselRoot.cradleDepth * vesselRoot.maxCraterDepth;
            const signedDepth = (m === "bar_top" || m === "bar_left") ? -rawDepth : rawDepth;
            const activeCrater = vesselRoot.hasCrater && Math.abs(signedDepth) > 0.05 && halfSpan > 0.5;
            const cx = vesselRoot.notchCenter;

            const isStaticBezier = activityAmp <= 0.005
                && vesselRoot.ripples.length === 0
                && (!activeCrater || (cx - halfSpan >= 0.0 && cx + halfSpan <= span));

            if (isStaticBezier) {
                const cpShoulder = halfSpan * (30.0 / 62.0);
                const cpBelly = halfSpan * (30.0 / 62.0);
                const c0 = cx - halfSpan;
                const c1 = cx + halfSpan;

                ctx.beginPath();
                if (m === "bar_bottom") {
                    ctx.moveTo(0.0, edge);
                    if (activeCrater) {
                        ctx.lineTo(c0, edge);
                        ctx.bezierCurveTo(c0 + cpShoulder, edge, cx - cpBelly, edge + signedDepth, cx, edge + signedDepth);
                        ctx.bezierCurveTo(cx + cpBelly, edge + signedDepth, c1 - cpShoulder, edge, c1, edge);
                    }
                    ctx.lineTo(W, edge);
                    ctx.lineTo(W, H);
                    ctx.lineTo(0.0, H);
                } else if (m === "bar_top") {
                    ctx.moveTo(0.0, edge);
                    if (activeCrater) {
                        ctx.lineTo(c0, edge);
                        ctx.bezierCurveTo(c0 + cpShoulder, edge, cx - cpBelly, edge + signedDepth, cx, edge + signedDepth);
                        ctx.bezierCurveTo(cx + cpBelly, edge + signedDepth, c1 - cpShoulder, edge, c1, edge);
                    }
                    ctx.lineTo(W, edge);
                    ctx.lineTo(W, 0.0);
                    ctx.lineTo(0.0, 0.0);
                } else if (m === "bar_left") {
                    ctx.moveTo(edge, 0.0);
                    if (activeCrater) {
                        ctx.lineTo(edge, c0);
                        ctx.bezierCurveTo(edge, c0 + cpShoulder, edge + signedDepth, cx - cpBelly, edge + signedDepth, cx);
                        ctx.bezierCurveTo(edge + signedDepth, cx + cpBelly, edge, c1 - cpShoulder, edge, c1);
                    }
                    ctx.lineTo(edge, H);
                    ctx.lineTo(0.0, H);
                    ctx.lineTo(0.0, 0.0);
                } else {
                    ctx.moveTo(edge, 0.0);
                    if (activeCrater) {
                        ctx.lineTo(edge, c0);
                        ctx.bezierCurveTo(edge, c0 + cpShoulder, edge + signedDepth, cx - cpBelly, edge + signedDepth, cx);
                        ctx.bezierCurveTo(edge + signedDepth, cx + cpBelly, edge, c1 - cpShoulder, edge, c1);
                    }
                    ctx.lineTo(edge, H);
                    ctx.lineTo(W, H);
                    ctx.lineTo(W, 0.0);
                }
                ctx.closePath();
                ctx.fillStyle = fillStr;
                ctx.fill();

                const sOff = (m === "bar_bottom" || m === "bar_right") ? 0.5 : -0.5;
                ctx.beginPath();
                if (m === "bar_bottom" || m === "bar_top") {
                    ctx.moveTo(0.0, edge + sOff);
                    if (activeCrater) {
                        ctx.lineTo(c0, edge + sOff);
                        ctx.bezierCurveTo(c0 + cpShoulder, edge + sOff, cx - cpBelly, edge + signedDepth + sOff, cx, edge + signedDepth + sOff);
                        ctx.bezierCurveTo(cx + cpBelly, edge + signedDepth + sOff, c1 - cpShoulder, edge + sOff, c1, edge + sOff);
                    }
                    ctx.lineTo(W, edge + sOff);
                } else {
                    ctx.moveTo(edge + sOff, 0.0);
                    if (activeCrater) {
                        ctx.lineTo(edge + sOff, c0);
                        ctx.bezierCurveTo(edge + sOff, c0 + cpShoulder, edge + signedDepth + sOff, cx - cpBelly, edge + signedDepth + sOff, cx);
                        ctx.bezierCurveTo(edge + signedDepth + sOff, cx + cpBelly, edge + sOff, c1 - cpShoulder, edge + sOff, c1);
                    }
                    ctx.lineTo(edge + sOff, H);
                }
                ctx.lineWidth = vesselRoot.strokeWidth;
                ctx.strokeStyle = strokeStr;
                ctx.stroke();
                return;
            }

            const samples = _buildBarSamplePositions(span, cx, halfSpan, activeCrater);
            const coastPts = new Array(samples.length);
            const innerPts = new Array(samples.length);
            const depthNorm = Math.max(0.001, Math.abs(signedDepth));
            const waveSign = (m === "bar_top" || m === "bar_left") ? 1.0 : -1.0;
            const inwardSign = (m === "bar_top" || m === "bar_left") ? -1.0 : 1.0;
            const maxCoord = (isVertical ? W : H) - 0.5;

            for (let i = 0; i < samples.length; i++) {
                const pos = samples[i];
                const u = pos / Math.max(1.0, span);
                const cradle = activeCrater ? _evalBezierCrater(pos - cx, halfSpan, signedDepth) : 0.0;
                const craterBell = activeCrater ? Math.min(1.0, Math.abs(cradle) / depthNorm) : 0.0;
                const endTaper = Math.min(1.0, Math.min(pos, span - pos) / 28.0);
                const taper = endTaper * (1.0 - 0.60 * craterBell);
                const simDisp = _sampleDisp(u);
                const harmonic = (
                    Math.sin(u * Math.PI * 8.0 - phase * 1.35) * 1.45 +
                    Math.cos(u * Math.PI * 13.0 + phase * 1.8) * 0.50
                ) * errMul * activityAmp;
                const waveOff = (simDisp + harmonic) * ampScale * taper;
                const val = Math.max(0.5, Math.min(maxCoord, edge + cradle + waveSign * waveOff));

                const oppHarmonic = (
                    Math.sin(u * Math.PI * 8.0 + phase * 1.35) * 1.25 +
                    Math.cos(u * Math.PI * 13.0 - phase * 1.8) * 0.45
                ) * errMul * activityAmp;
                const innerVal = Math.max(0.5, Math.min(maxCoord, edge + cradle + inwardSign * 4.5 + waveSign * (simDisp * 0.65 - oppHarmonic * ampScale) * taper));

                if (isVertical) {
                    coastPts[i] = { x: val, y: pos };
                    innerPts[i] = { x: innerVal, y: pos };
                } else {
                    coastPts[i] = { x: pos, y: val };
                    innerPts[i] = { x: pos, y: innerVal };
                }
            }

            function traceBarPoly() {
                ctx.beginPath();
                ctx.moveTo(coastPts[0].x, coastPts[0].y);
                for (let i = 1; i < coastPts.length; i++) {
                    ctx.lineTo(coastPts[i].x, coastPts[i].y);
                }
                if (m === "bar_bottom") {
                    ctx.lineTo(W, H);
                    ctx.lineTo(0.0, H);
                } else if (m === "bar_top") {
                    ctx.lineTo(W, 0.0);
                    ctx.lineTo(0.0, 0.0);
                } else if (m === "bar_left") {
                    ctx.lineTo(0.0, H);
                    ctx.lineTo(0.0, 0.0);
                } else {
                    ctx.lineTo(W, H);
                    ctx.lineTo(W, 0.0);
                }
                ctx.closePath();
            }

            traceBarPoly();
            ctx.fillStyle = fillStr;
            ctx.fill();

            if (vesselRoot.ripples.length > 0 || activityAmp > 0.01) {
                ctx.save();
                traceBarPoly();
                ctx.clip();

                _paintRipples(ctx, W, H, dangerCol, accentCol);

                if (activityAmp > 0.01) {
                    const lineAlpha = vesselRoot.dangerState
                        ? (0.24 * activityAmp)
                        : (0.20 * activityAmp);
                    ctx.beginPath();
                    ctx.moveTo(innerPts[0].x, innerPts[0].y);
                    for (let i = 1; i < innerPts.length; i++) {
                        ctx.lineTo(innerPts[i].x, innerPts[i].y);
                    }
                    ctx.lineWidth = 1.0;
                    ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, lineAlpha).toString();
                    ctx.stroke();
                }

                ctx.restore();
            }

            const sOff = (m === "bar_bottom" || m === "bar_right") ? 0.5 : -0.5;
            ctx.beginPath();
            if (isVertical) {
                ctx.moveTo(coastPts[0].x + sOff, coastPts[0].y);
                for (let i = 1; i < coastPts.length; i++) {
                    ctx.lineTo(coastPts[i].x + sOff, coastPts[i].y);
                }
            } else {
                ctx.moveTo(coastPts[0].x, coastPts[0].y + sOff);
                for (let i = 1; i < coastPts.length; i++) {
                    ctx.lineTo(coastPts[i].x, coastPts[i].y + sOff);
                }
            }
            ctx.lineWidth = vesselRoot.strokeWidth;
            ctx.strokeStyle = strokeStr;
            ctx.stroke();
        }

        onPaint: {
            const ctx = getContext("2d");
            if (!ctx) return;
            ctx.clearRect(0, 0, width, height);

            const W = vesselRoot.width;
            const H = vesselRoot.height;
            if (W <= 2.0 || H <= 2.0) return;

            const ox = vesselRoot.sideBleed;
            const oy = vesselRoot.topBleed;

            const fillStr = vesselRoot.fillColor.toString();
            const dangerCol = (vesselRoot.theme && vesselRoot.theme.statusDanger !== undefined)
                ? vesselRoot.theme.statusDanger
                : vesselRoot.accentColor;
            const strokeStr = (vesselRoot.dangerState
                ? dangerCol
                : ((vesselRoot.hasTextFocus || vesselRoot.highlightEdge)
                    ? Qt.rgba(vesselRoot.accentColor.r, vesselRoot.accentColor.g, vesselRoot.accentColor.b, 0.62)
                    : vesselRoot.strokeColor)).toString();
            const accentCol = vesselRoot.dangerState ? dangerCol : vesselRoot.accentColor;
            const ampScale = vesselRoot.waveAmplitudeScale;
            const activityAmp = vesselRoot.continuousBreathing
                ? 1.0
                : Math.min(1.0, Math.max(vesselRoot.hoverMix, vesselRoot._peakMotion * 0.45));
            const phase = vesselRoot._wavePhase;
            const errMul = vesselRoot.dangerState ? 1.35 : 1.0;

            ctx.save();
            ctx.translate(ox, oy);

            if (vesselRoot.mode === "card") {
                _paintCard(ctx, W, H, oy, fillStr, strokeStr, accentCol, dangerCol, activityAmp, phase, ampScale, errMul);
            } else {
                _paintBar(ctx, W, H, fillStr, strokeStr, accentCol, dangerCol, activityAmp, phase, ampScale, errMul);
            }

            ctx.restore();
        }
    }
}
