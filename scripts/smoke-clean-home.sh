#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

echo "[smoke] 1/3 Escaneando rastros personales en el repositorio..."
scan_targets=(
    "${REPO_DIR}/src"
    "${REPO_DIR}/dots"
    "${REPO_DIR}/manifests"
    "${REPO_DIR}/scripts"
    "${REPO_DIR}/nix"
    "${REPO_DIR}/bootstrap.sh"
    "${REPO_DIR}/README.md"
)
matches="$(grep -rnI -E 'padalogu|Descargas/Antigravity|sync_antigravity_chats\.py' \
    --exclude='smoke-clean-home.sh' \
    "${scan_targets[@]}" || true)"
if [[ -n "$matches" ]]; then
    echo "[smoke] ERROR: Se detectaron rastros personales en el repositorio:" >&2
    echo "$matches" >&2
    exit 1
fi
echo "[smoke]   -> 0 coincidencias personales."

echo "[smoke] 2/3 Validando archivos Lua de Hyprland..."
if command -v luac >/dev/null 2>&1; then
    lua_count=0
    while IFS= read -r -d '' lua_file; do
        lua_count=$((lua_count + 1))
        luac -p "$lua_file"
    done < <(find "${REPO_DIR}/dots/hypr" -name '*.lua' -print0 | sort -z)
    echo "[smoke]   -> ${lua_count} archivos Lua validados con luac -p."
else
    echo "[smoke]   -> luac no disponible; validación Lua omitida."
fi

echo "[smoke] 3/3 Ejecutando flujo CLI completo en \$HOME aislado..."
cargo build --quiet --manifest-path "${REPO_DIR}/Cargo.toml"
CLI_BIN="${REPO_DIR}/target/debug/nimbo"

TMP_HOME="$(mktemp -d)"
trap 'rm -rf "$TMP_HOME"' EXIT
mkdir -p \
    "$TMP_HOME/run" \
    "$TMP_HOME/.config" \
    "$TMP_HOME/.local/state" \
    "$TMP_HOME/.cache" \
    "$TMP_HOME/.local/share"
chmod 700 "$TMP_HOME/run"

run_iso() {
    env -u DBUS_SESSION_BUS_ADDRESS \
        -u HYPRLAND_INSTANCE_SIGNATURE \
        -u BROWSER \
        HOME="$TMP_HOME" \
        XDG_CONFIG_HOME="$TMP_HOME/.config" \
        XDG_STATE_HOME="$TMP_HOME/.local/state" \
        XDG_CACHE_HOME="$TMP_HOME/.cache" \
        XDG_DATA_HOME="$TMP_HOME/.local/share" \
        XDG_RUNTIME_DIR="$TMP_HOME/run" \
        NIMBO_ROOT="$REPO_DIR" \
        "$CLI_BIN" "$@"
}

run_iso install --non-interactive --dry-run --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert d.get('ok') is True and d.get('dry_run') is True, d
"

run_iso link --dry-run --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert isinstance(d, list) and len(d) >= 1 and all(x.get('dry_run') is True for x in d), d
"

run_iso link --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert isinstance(d, list) and len(d) >= 1 and all(x.get('dry_run') is False for x in d), d
"

for sym in \
    "$TMP_HOME/.config/quickshell/nimbo" \
    "$TMP_HOME/.config/hypr" \
    "$TMP_HOME/.config/nimbo/defaults.conf"; do
    if [[ ! -L "$sym" ]]; then
        echo "[smoke] ERROR: Symlink esperado no creado en entorno aislado: $sym" >&2
        exit 1
    fi
done

run_iso refresh-config --no-reload --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert d.get('ok') is True, d
"

for cfg in \
    "$TMP_HOME/.config/nimbo/nimbo.conf" \
    "$TMP_HOME/.config/nimbo/hypr-user.lua"; do
    if [[ ! -f "$cfg" ]]; then
        echo "[smoke] ERROR: Archivo generado esperado faltante en entorno aislado: $cfg" >&2
        exit 1
    fi
done

run_iso config list --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
items = d.get('items', [])
assert len(items) >= 190, f'Claves insuficientes: {len(items)}'
"

run_iso config get apps.browser --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert d.get('value') == 'firefox', d
"

run_iso config set apps.browser firefox --no-reload --no-hooks --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert d.get('ok') is True and d.get('value') == 'firefox', d
"

run_iso config sync-apps --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
items = d.get('items', [])
assert d.get('ok') is True and len(items) >= 4, d
"

run_iso doctor --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert isinstance(d, dict) and bool(d.get('distro')), d
assert d.get('issues_found') == [], f'Issues inesperados en clean HOME: {d.get(\"issues_found\")}'
"

run_iso unlink --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
assert isinstance(d, list) and len(d) >= 1, d
"

for sym in \
    "$TMP_HOME/.config/quickshell/nimbo" \
    "$TMP_HOME/.config/hypr" \
    "$TMP_HOME/.config/nimbo/defaults.conf"; do
    if [[ -L "$sym" ]]; then
        echo "[smoke] ERROR: Symlink no eliminado tras unlink en entorno aislado: $sym" >&2
        exit 1
    fi
done

echo "[smoke] OK — Todos los controles en \$HOME aislado pasaron."
