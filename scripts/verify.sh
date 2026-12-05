#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
LIVE_MODE=0

for arg in "$@"; do
    case "$arg" in
        --live)
            LIVE_MODE=1
            ;;
        -h|--help)
            cat <<'EOF'
Uso: ./scripts/verify.sh [--live]
Ejecuta la suite QA completa de Nimbo:
  1. Verificación de 0 crates externos en Cargo.toml
  2. cargo test completo
  3. qmllint Qt6 sobre todos los archivos .qml (dots/quickshell y dots/sddm)
  4. Guardia ES2019+ para motor V4 Qt6 y guardia estricta 0 #hex en componentes clave
  5. Integridad de orígenes [[links]] en manifests/packages.toml
  6. Sintaxis de bootstrap.sh, verify.sh, smoke-clean-home.sh, dots/hypr/*.lua, dots/zsh/.zshrc y completions zsh/bash/fish
  --live  Ejecuta además doctor --json validando ram_budget_ok=true e issues_found=[]
EOF
            exit 0
            ;;
        *)
            echo "[verify] Opción desconocida: $arg" >&2
            exit 1
            ;;
    esac
done

echo "[verify] 1/7 Verificando Cargo.toml (0 crates externos)..."
if command -v python3 >/dev/null 2>&1; then
    python3 - "${REPO_DIR}/Cargo.toml" <<'PY'
import sys, tomllib
with open(sys.argv[1], "rb") as f:
    data = tomllib.load(f)
for sec in ("dependencies", "dev-dependencies", "build-dependencies"):
    deps = data.get(sec) or {}
    if deps:
        print(f"[verify] ERROR: Cargo.toml contiene dependencias bajo [{sec}]: {list(deps)}", file=sys.stderr)
        sys.exit(1)
PY
fi

echo "[verify] 2/7 Ejecutando cargo test..."
cargo test --manifest-path "${REPO_DIR}/Cargo.toml"

echo "[verify] 3/7 Ejecutando Qt6 qmllint sobre QML..."
QMLLINT_BIN=""
for cand in /usr/lib/qt6/bin/qmllint /usr/lib64/qt6/bin/qmllint "$(command -v qmllint6 2>/dev/null || true)" "$(command -v qmllint 2>/dev/null || true)"; do
    [[ -n "$cand" && -x "$cand" ]] || continue
    if "$cand" --version 2>&1 | grep -Eq '\b6\.'; then
        QMLLINT_BIN="$cand"
        break
    fi
done

if [[ -z "$QMLLINT_BIN" ]]; then
    echo "[verify] ERROR: No se encontró qmllint Qt 6 en el sistema." >&2
    exit 1
fi

qml_count=0
qml_fail=0
while IFS= read -r -d '' qml_file; do
    qml_count=$((qml_count + 1))
    if ! out="$("$QMLLINT_BIN" "$qml_file" 2>&1)"; then
        echo "[verify] FAIL qmllint: $qml_file" >&2
        echo "$out" >&2
        qml_fail=$((qml_fail + 1))
    fi
done < <(find "${REPO_DIR}/dots/quickshell" "${REPO_DIR}/dots/sddm" -name '*.qml' -print0 | sort -z)

if (( qml_fail > 0 )); then
    echo "[verify] ERROR: ${qml_fail}/${qml_count} archivos QML fallaron qmllint." >&2
    exit 1
fi
echo "[verify]   -> ${qml_count} archivos QML validados con $("${QMLLINT_BIN}" --version)."

echo "[verify] 4/7 Verificando guardias ES2019+ y literales #hex estrictos..."
if grep -rnE '\.(trimStart|trimEnd|replaceAll|flatMap)\(|Object\.hasOwn\(' \
    "${REPO_DIR}/dots/quickshell" "${REPO_DIR}/dots/sddm" >/dev/null 2>&1; then
    echo "[verify] ERROR: Método JS ES2019+ incompatible con Qt6 V4 detectado:" >&2
    grep -rnE '\.(trimStart|trimEnd|replaceAll|flatMap)\(|Object\.hasOwn\(' \
        "${REPO_DIR}/dots/quickshell" "${REPO_DIR}/dots/sddm" >&2
    exit 1
fi

python3 - "${REPO_DIR}" <<'PY'
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
strict_files = [
    "dots/quickshell/NimboMonitorApp.qml",
    "dots/quickshell/LockScreenModal.qml",
    "dots/quickshell/DesktopWidgetsLayer.qml",
    "dots/quickshell/widgets/DesktopWidgetFrame.qml",
    "dots/quickshell/RecordingControlOverlay.qml",
    "dots/sddm/nimbo/Main.qml",
    "dots/sddm/nimbo/NimboLogo.qml",
    "dots/sddm/nimbo/NimboGreeterIcon.qml",
]
hex_re = re.compile(r"#[0-9a-fA-F]{3,8}\b")
bad = False
for rel in strict_files:
    path = root / rel
    for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        code = line.split("//", 1)[0]
        if hex_re.search(code):
            print(f"[verify] ERROR literal #hex en archivo estricto {rel}:{lineno}: {line.strip()}", file=sys.stderr)
            bad = True
if bad:
    sys.exit(1)
PY

echo "[verify] 5/7 Verificando integridad de [[links]] en manifests/packages.toml..."
python3 - "${REPO_DIR}" <<'PY'
import pathlib, sys, tomllib
root = pathlib.Path(sys.argv[1])
with open(root / "manifests/packages.toml", "rb") as f:
    manifest = tomllib.load(f)
missing = []
for link in manifest.get("links", []):
    src = link.get("source", "")
    if not (root / src).exists():
        missing.append((link.get("module", "?"), src))
if missing:
    for mod, src in missing:
        print(f"[verify] ERROR: origen faltante para [[links]] '{mod}': {src}", file=sys.stderr)
    sys.exit(1)
print(f"[verify]   -> {len(manifest.get('links', []))} entradas [[links]] verificadas.")
PY

echo "[verify] 6/7 Verificando sintaxis de scripts shell y completions..."
bash -n "${REPO_DIR}/bootstrap.sh"
bash -n "${REPO_DIR}/scripts/verify.sh"
if [[ -f "${REPO_DIR}/scripts/smoke-clean-home.sh" ]]; then
    bash -n "${REPO_DIR}/scripts/smoke-clean-home.sh"
fi
if command -v luac >/dev/null 2>&1; then
    lua_count=0
    while IFS= read -r -d '' lua_file; do
        lua_count=$((lua_count + 1))
        luac -p "$lua_file"
    done < <(find "${REPO_DIR}/dots/hypr" -name '*.lua' -print0 | sort -z)
    echo "[verify]   -> ${lua_count} archivos Lua de Hyprland validados con luac -p."
fi
if command -v zsh >/dev/null 2>&1; then
    zsh -n "${REPO_DIR}/dots/zsh/.zshrc"
fi

cargo build --quiet --manifest-path "${REPO_DIR}/Cargo.toml"
CLI_BIN="${REPO_DIR}/target/debug/nimbo"

NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" completions bash | bash -n
if command -v zsh >/dev/null 2>&1; then
    NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" completions zsh | zsh -n
fi
if command -v fish >/dev/null 2>&1; then
    NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" completions fish | fish -n
fi
NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" completions zsh --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert d['ok'] and d['shell']=='zsh' and len(d['script'])>200"
NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" snapshot status --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert 'btrfs_root' in d and 'snapshot_tool' in d and 'topology' in d"
NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" refresh-config --dry-run --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert d['ok'] is True and d['dry_run'] is True"
NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" update --dry-run --no-pull --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert d['ok'] is True and d['dry_run'] is True and len(d.get('steps', [])) >= 7"
NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" hooks status --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert d['ok'] is True and len(d.get('events', [])) == 3"
NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" hooks list --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert d['ok'] is True"
NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" plugins catalog --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert d['ok'] is True and len(d.get('plugins', [])) == 4"
(
    TMP_XDG="$(mktemp -d)"
    trap 'rm -rf "$TMP_XDG"' EXIT
    XDG_CONFIG_HOME="$TMP_XDG" NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" plugins install pomodoro --bar --json >/dev/null
    XDG_CONFIG_HOME="$TMP_XDG" NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" plugins install world-clock --bar --json >/dev/null
    XDG_CONFIG_HOME="$TMP_XDG" NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" plugins install countdown --bar --json >/dev/null
    XDG_CONFIG_HOME="$TMP_XDG" NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" plugins install habits --json >/dev/null
    XDG_CONFIG_HOME="$TMP_XDG" NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" plugins validate --strict --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert d['ok'] is True and d['checked'] == 4 and d['failed'] == 0
for r in d['reports']:
    assert r['qmllint_checked'] is True and r['warning_count'] == 0 and r['error_count'] == 0, r
print('[verify]   -> 4 plantillas de plugins validadas con --strict + Qt6 qmllint (0 errores, 0 warnings).')
"
)
NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" install --dry-run --non-interactive --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert d['ok'] is True and d['dry_run'] is True and d['non_interactive'] is True and d['plan']['install_sddm_greeter'] is False and len(d.get('steps', [])) == 11"
NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" install --dry-run --non-interactive --skip-pkgs --theme light --scheme nimbo-oro --plugins pomodoro,world-clock --hooks all --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert d['ok'] is True and d['plan']['theme_polarity']=='light' and d['plan']['color_mode']=='nimbo-oro' and d['plan']['selected_plugins']==['pomodoro','world-clock'] and len(d['plan']['selected_hooks'])==3"

if (( LIVE_MODE == 1 )); then
    echo "[verify] 7/7 Verificando entorno vivo (doctor --json)..."
    NIMBO_ROOT="${REPO_DIR}" "$CLI_BIN" doctor --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert d.get('ram_budget_ok') is True, f\"RAM fuera de presupuesto: {d.get('quickshell_rss_mib')} MiB\"
issues = d.get('issues_found') or []
assert len(issues) == 0, f'Incidencias detectadas por doctor: {issues}'
print(f\"[verify]   -> Live OK: quickshell={d.get('quickshell_rss_mib')} MiB, total={d.get('total_shell_rss_mib')} MiB, issues=0\")
"
else
    echo "[verify] 7/7 Chequeo en vivo omitido (usa ./scripts/verify.sh --live para incluir doctor --json)."
fi

echo "[verify] OK — Todos los controles pasaron."
