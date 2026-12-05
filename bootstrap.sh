#!/usr/bin/env bash
# nimbo bootstrap — Inicializador multi-distro (Arch/CachyOS, Fedora, NixOS)
# Semilla mínima -> compila nimbo -> sincroniza paquetes vía `nimbo pkgs --raw` -> `nimbo link` -> `nimbo doctor`
set -euo pipefail

REPO_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
NIMBO_BIN="${BIN_DIR}/nimbo"

ASSUME_YES=0
DRY_RUN=0
SKIP_PKGS=0
SKIP_LINK=0
FORCE_TUI=0
NO_TUI=0

usage() {
    cat <<'EOF'
Uso: ./bootstrap.sh [opciones]

Opciones:
  -y, --yes         Acepta automáticamente las confirmaciones interactivas (modo sin TUI)
  --tui             Fuerza la apertura del instalador interactivo TUI (`nimbo install`)
  --no-tui          Ejecuta el flujo clásico por consola sin abrir el instalador TUI
  --dry-run         Compila nimbo y previsualiza paquetes y enlaces sin aplicar cambios al sistema
  --skip-pkgs       Omite la instalación de dependencias de sistema declaradas en manifests/packages.toml
  --skip-link       Omite el enlazado transaccional de dotfiles (nimbo link)
  -h, --help        Muestra esta ayuda
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -y|--yes) ASSUME_YES=1 ;;
        --tui) FORCE_TUI=1; NO_TUI=0 ;;
        --no-tui) NO_TUI=1; FORCE_TUI=0 ;;
        --dry-run) DRY_RUN=1 ;;
        --skip-pkgs) SKIP_PKGS=1 ;;
        --skip-link) SKIP_LINK=1 ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "[nimbo] Opción desconocida: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
    shift
done

confirm_action() {
    local prompt="$1"
    if [ "${ASSUME_YES}" -eq 1 ]; then
        return 0
    fi
    if [ ! -t 0 ]; then
        echo "[nimbo] Entrada no interactiva detectada; omitiendo paso sin --yes: ${prompt}" >&2
        return 1
    fi
    printf "%s [s/N]: " "${prompt}"
    local reply=""
    read -r reply || return 1
    case "${reply}" in
        s|S|si|SI|y|Y|yes|YES) return 0 ;;
        *) return 1 ;;
    esac
}

run_priv() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        echo "[nimbo] Error: se requiere root o 'sudo' para ejecutar: $*" >&2
        return 1
    fi
}

detect_distro() {
    if [ -f /etc/os-release ]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        case "${ID:-}" in
            cachyos|arch|endeavouros|manjaro) echo "arch" ;;
            fedora) echo "fedora" ;;
            nixos) echo "nixos" ;;
            *)
                case "${ID_LIKE:-}" in
                    *arch*) echo "arch" ;;
                    *fedora*|*rhel*) echo "fedora" ;;
                    *) echo "unknown" ;;
                esac
                ;;
        esac
    else
        echo "unknown"
    fi
}

DISTRO="$(detect_distro)"

ensure_rust_seed() {
    if command -v cargo >/dev/null 2>&1 && command -v rustc >/dev/null 2>&1; then
        return 0
    fi

    echo "[nimbo] Toolchain Rust (cargo/rustc) no detectada para '${DISTRO}'."
    if [ "${DRY_RUN}" -eq 1 ]; then
        echo "[nimbo] [DRY-RUN] Se requiere instalar rust/cargo antes de compilar."
        exit 1
    fi

    case "${DISTRO}" in
        arch)
            if confirm_action "¿Instalar semilla base (rust, base-devel, git) con pacman?"; then
                if ! compgen -G "/var/lib/pacman/sync/*.db" >/dev/null 2>&1; then
                    run_priv pacman -Sy
                fi
                if [ "${ASSUME_YES}" -eq 1 ]; then
                    run_priv pacman -S --needed --noconfirm rust base-devel git
                else
                    run_priv pacman -S --needed rust base-devel git
                fi
            else
                echo "[nimbo] Cancelado: cargo/rustc es requerido para compilar nimbo." >&2
                exit 1
            fi
            ;;
        fedora)
            if confirm_action "¿Instalar semilla base (rust, cargo, gcc, git) con dnf?"; then
                if [ "${ASSUME_YES}" -eq 1 ]; then
                    run_priv dnf install -y rust cargo gcc git
                else
                    run_priv dnf install rust cargo gcc git
                fi
            else
                echo "[nimbo] Cancelado: cargo/rustc es requerido para compilar nimbo." >&2
                exit 1
            fi
            ;;
        nixos)
            echo "[nimbo] En NixOS ejecuta dentro de: nix-shell -p rustc cargo gcc git" >&2
            exit 1
            ;;
        *)
            echo "[nimbo] Distribución no soportada automáticamente. Instala rustup/cargo manualmente." >&2
            exit 1
            ;;
    esac
}

sync_manifest_packages() {
    if [ "${SKIP_PKGS}" -eq 1 ]; then
        echo "[nimbo] Omitiendo sincronización de paquetes (--skip-pkgs)."
        return 0
    fi

    local raw_pkgs=""
    if ! raw_pkgs="$(NIMBO_ROOT="${REPO_DIR}" "${NIMBO_BIN}" pkgs --raw 2>/dev/null)"; then
        echo "[nimbo] Aviso: 'nimbo pkgs --raw' no disponible; mostrando plan declarativo:" >&2
        NIMBO_ROOT="${REPO_DIR}" "${NIMBO_BIN}" pkgs
        return 0
    fi

    local -a pkgs=()
    local token
    for token in ${raw_pkgs}; do
        [ -n "${token}" ] && pkgs+=("${token}")
    done

    if [ "${#pkgs[@]}" -eq 0 ]; then
        echo "[nimbo] No se resolvieron paquetes pendientes desde manifests/packages.toml."
        return 0
    fi

    if [ "${DRY_RUN}" -eq 1 ]; then
        echo "[nimbo] [DRY-RUN] Paquetes declarados (${DISTRO}, ${#pkgs[@]} total):"
        printf '  %s\n' "${pkgs[*]}"
        return 0
    fi

    case "${DISTRO}" in
        arch)
            local -a repo_pkgs=()
            local -a aur_pkgs=()
            for token in "${pkgs[@]}"; do
                if pacman -Si "${token}" >/dev/null 2>&1; then
                    repo_pkgs+=("${token}")
                else
                    aur_pkgs+=("${token}")
                fi
            done

            if [ "${#repo_pkgs[@]}" -gt 0 ]; then
                echo "[nimbo] Paquetes oficiales Arch detectados (${#repo_pkgs[@]})."
                if confirm_action "¿Sincronizar paquetes faltantes con 'pacman -S --needed'?"; then
                    if [ "${ASSUME_YES}" -eq 1 ]; then
                        run_priv pacman -S --needed --noconfirm "${repo_pkgs[@]}"
                    else
                        run_priv pacman -S --needed "${repo_pkgs[@]}"
                    fi
                fi
            fi

            if [ "${#aur_pkgs[@]}" -gt 0 ]; then
                local aur_helper=""
                if command -v paru >/dev/null 2>&1; then
                    aur_helper="paru"
                elif command -v yay >/dev/null 2>&1; then
                    aur_helper="yay"
                fi

                if [ -n "${aur_helper}" ]; then
                    echo "[nimbo] Paquetes AUR detectados: ${aur_pkgs[*]}"
                    if confirm_action "¿Sincronizar paquetes AUR faltantes con '${aur_helper} -S --needed'?"; then
                        if [ "${ASSUME_YES}" -eq 1 ]; then
                            "${aur_helper}" -S --needed --noconfirm "${aur_pkgs[@]}"
                        else
                            "${aur_helper}" -S --needed "${aur_pkgs[@]}"
                        fi
                    fi
                else
                    echo "[nimbo] Nota: instala un helper AUR (paru/yay) para: ${aur_pkgs[*]}"
                fi
            fi
            ;;
        fedora)
            echo "[nimbo] Paquetes Fedora detectados (${#pkgs[@]})."
            echo "[nimbo] Nota COPR recomendados: solopasha/hyprland, errornointernet/quickshell, varlad/yazi, atim/starship"
            if confirm_action "¿Sincronizar paquetes faltantes con 'dnf install --skip-unavailable'?"; then
                if [ "${ASSUME_YES}" -eq 1 ]; then
                    run_priv dnf install -y --skip-unavailable "${pkgs[@]}"
                else
                    run_priv dnf install --skip-unavailable "${pkgs[@]}"
                fi
            fi
            ;;
        nixos)
            echo "[nimbo] NixOS detectado: incorpora estos paquetes de nixpkgs en tu configuration.nix / flake:"
            printf '  %s\n' "${pkgs[*]}"
            ;;
        *)
            echo "[nimbo] Distribución '${DISTRO}': revisa manualmente 'nimbo pkgs'."
            ;;
    esac
}

sync_symlinks() {
    if [ "${SKIP_LINK}" -eq 1 ]; then
        echo "[nimbo] Omitiendo enlazado de dotfiles (--skip-link)."
        return 0
    fi

    echo "[nimbo] Previsualizando enlaces declarativos (dry-run)..."
    NIMBO_ROOT="${REPO_DIR}" "${NIMBO_BIN}" link --dry-run

    if [ "${DRY_RUN}" -eq 1 ]; then
        return 0
    fi

    if confirm_action "¿Aplicar enlaces simbólicos transaccionales con respaldo automático de archivos previos?"; then
        NIMBO_ROOT="${REPO_DIR}" "${NIMBO_BIN}" link
    else
        echo "[nimbo] Enlazado omitido por el usuario."
    fi
}

run_tui_installer() {
    set -- install
    if [ "${DRY_RUN}" -eq 1 ]; then
        set -- "$@" --dry-run
    fi
    if [ "${SKIP_PKGS}" -eq 1 ]; then
        set -- "$@" --skip-pkgs
    fi
    if [ "${SKIP_LINK}" -eq 1 ]; then
        set -- "$@" --skip-link
    fi
    NIMBO_ROOT="${REPO_DIR}" "${NIMBO_BIN}" "$@"
}

# 1. Semilla mínima de compilación
ensure_rust_seed

# 2. Compilación e instalación local de nimbo (0 crates externos)
mkdir -p "${BIN_DIR}"
echo "[nimbo] Compilando motor nimbo (release)..."
cargo build --release --manifest-path "${REPO_DIR}/Cargo.toml"
install -Dm755 "${REPO_DIR}/target/release/nimbo" "${NIMBO_BIN}"
echo "[nimbo] Binario instalado: ${NIMBO_BIN}"

if [ "${FORCE_TUI}" -eq 1 ] || { [ "${ASSUME_YES}" -eq 0 ] && [ "${NO_TUI}" -eq 0 ] && [ -t 0 ] && [ -t 1 ]; }; then
    echo "[nimbo] Iniciando instalador interactivo TUI (nimbo install)..."
    run_tui_installer
    exit $?
fi

# 3. Sincronización de dependencias en tiempo de ejecución desde manifests/packages.toml
sync_manifest_packages

# 4. Enlazado transaccional de configuraciones
sync_symlinks

# 4.5 Sembrado local de ~/.config/nimbo/nimbo.conf y directorios base (escribibles, sin symlink al repo)
NIMBO_CFG_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/nimbo"
NIMBO_STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/nimbo"
if [ "${DRY_RUN}" -eq 0 ]; then
    mkdir -p "${NIMBO_CFG_DIR}/plugins" "${NIMBO_STATE_DIR}"
    if [ ! -e "${NIMBO_CFG_DIR}/nimbo.conf" ] && [ ! -L "${NIMBO_CFG_DIR}/nimbo.conf" ]; then
        echo "[nimbo] Inicializando configuración local escribible en ${NIMBO_CFG_DIR}/nimbo.conf..."
        NIMBO_ROOT="${REPO_DIR}" "${NIMBO_BIN}" refresh-config --no-backup --no-reload
    fi
fi

# 5. Verificación final de estado y telemetría
echo "[nimbo] Ejecutando auditoría final (nimbo doctor)..."
NIMBO_ROOT="${REPO_DIR}" "${NIMBO_BIN}" doctor
