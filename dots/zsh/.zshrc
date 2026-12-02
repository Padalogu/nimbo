# ==============================================================================
# Oh My Zsh & Plugins Setup
# ==============================================================================
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
ZSH_CUSTOM="$ZSH/custom"

# Install Oh-My-Zsh and plugins only when git is available in interactive shells
if [[ -o interactive ]] && command -v git >/dev/null 2>&1; then
  if [[ ! -d "$ZSH" ]]; then
    echo "Installing Oh-My-Zsh..."
    git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$ZSH" >/dev/null 2>&1
  fi

  if [[ -d "$ZSH" && ! -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]]; then
    echo "Installing zsh-autosuggestions..."
    git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions" >/dev/null 2>&1
  fi

  if [[ -d "$ZSH" && ! -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]]; then
    echo "Installing zsh-syntax-highlighting..."
    git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" >/dev/null 2>&1
  fi
fi

plugins=(git)
[[ -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]] && plugins+=(zsh-autosuggestions)
[[ -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]] && plugins+=(zsh-syntax-highlighting)

[[ -f "$ZSH/oh-my-zsh.sh" ]] && source "$ZSH/oh-my-zsh.sh"

# ==============================================================================
# History Configuration
# ==============================================================================
HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000

setopt HIST_IGNORE_ALL_DUPS
setopt APPEND_HISTORY
setopt INC_APPEND_HISTORY
setopt SHARE_HISTORY

# ==============================================================================
# Custom Functions
# ==============================================================================

# Automatically list directory contents upon changing directories
chpwd() {
  ls
}

# ==============================================================================
# Herramientas de optimización y conversión de imágenes por lote
# ==============================================================================

img-convert-batch() {
  setopt local_options extended_glob
  local target_fmt="${1:l}"
  shift 2>/dev/null

  if [[ -z "$target_fmt" ]]; then
    echo "Uso: img-all <formato: webp|jpg|png|avif> [calidad 1-100] [carpeta]"
    return 1
  fi

  # Calidad por defecto según el formato
  local quality=82
  case "$target_fmt" in
    jpg|jpeg) quality=85 ;;
    webp)     quality=82 ;;
    avif)     quality=80 ;;
    png)      quality=100 ;;
    *)        quality=85 ;;
  esac

  local target_dir="."

  # Detectar argumentos numéricos (calidad) o rutas de directorio
  for arg in "$@"; do
    if [[ "$arg" =~ ^[0-9]+$ ]]; then
      quality="$arg"
    elif [[ -d "$arg" ]]; then
      target_dir="$arg"
    fi
  done

  local out_dir="${target_dir}/${target_fmt}"
  mkdir -p "$out_dir"
  local count=0
  local total_before=0
  local total_after=0

  for img in "$target_dir"/*.(#i)(png|jpg|jpeg|webp|avif|gif|tiff|bmp)(N); do
    [[ -f "$img" ]] || continue
    local ext="${img:e:l}"

    # Omitir si la imagen ya está en el formato de destino
    if [[ "$ext" == "$target_fmt" || ( "$target_fmt" =~ ^(jpg|jpeg)$ && "$ext" =~ ^(jpg|jpeg)$ ) ]]; then
      continue
    fi

    local filename="${img:t}"
    local name_no_ext="${filename:r}"
    local output="${out_dir}/${name_no_ext}.${target_fmt}"

    printf "Convirtiendo: %-32s -> .%-4s " "$filename" "$target_fmt"

    local ok=0
    case "$target_fmt" in
      webp)
        if cwebp -quiet -q "$quality" "$img" -o "$output" 2>/dev/null || magick "$img" -quality "$quality" "$output" 2>/dev/null; then
          ok=1
        fi
        ;;
      jpg|jpeg)
        # -background white -flatten evita fondos negros si la imagen original tenía transparencia
        if magick "$img" -background white -flatten -alpha off -quality "$quality" "$output" 2>/dev/null; then
          ok=1
        fi
        ;;
      png)
        if magick "$img" "$output" 2>/dev/null; then
          ok=1
        fi
        ;;
      avif)
        if magick "$img" -quality "$quality" "$output" 2>/dev/null; then
          ok=1
        fi
        ;;
      *)
        if magick "$img" -quality "$quality" "$output" 2>/dev/null; then
          ok=1
        fi
        ;;
    esac

    if (( ok )); then
      local b_size=$(stat -c%s "$img")
      local a_size=$(stat -c%s "$output")
      total_before=$(( total_before + b_size ))
      total_after=$(( total_after + a_size ))

      local b_human=$(numfmt --to=iec-i --suffix=B "$b_size" 2>/dev/null || echo "${b_size}B")
      local a_human=$(numfmt --to=iec-i --suffix=B "$a_size" 2>/dev/null || echo "${a_size}B")

      if (( b_size > 0 && a_size < b_size )); then
        local pct=$(( 100 - (a_size * 100 / b_size) ))
        echo "✓ ($b_human -> $a_human, -$pct%)"
      else
        echo "✓ ($b_human -> $a_human)"
      fi
      ((count++))
    else
      echo "✗ Error al convertir"
    fi
  done

  if (( count == 0 )); then
    echo "No se encontraron imágenes compatibles para convertir a .$target_fmt en '$target_dir'."
  else
    local tb_human=$(numfmt --to=iec-i --suffix=B "$total_before" 2>/dev/null || echo "${total_before}B")
    local ta_human=$(numfmt --to=iec-i --suffix=B "$total_after" 2>/dev/null || echo "${total_after}B")
    print "\nResumen: $count imágenes convertidas a .$target_fmt (calidad $quality%)."
    if (( total_before > total_after )); then
      local total_pct=$(( 100 - (total_after * 100 / (total_before > 0 ? total_before : 1)) ))
      print "Peso total: $tb_human -> $ta_human (Ahorro del $total_pct%)."
    else
      print "Peso total: $tb_human -> $ta_human"
    fi
    print "Carpeta destino: $out_dir"
  fi
}

# Atajos directos por formato:
webp-all() { img-convert-batch webp "$@"; }
jpg-all()  { img-convert-batch jpg "$@"; }
png-all()  { img-convert-batch png "$@"; }
avif-all() { img-convert-batch avif "$@"; }
img-all()  { img-convert-batch "$@"; }



# Dynamic Fastfetch with Nimbo / Matugen Colors
function fetch() {
    command -v fastfetch >/dev/null 2>&1 || return 0

    local color_file="${XDG_STATE_HOME:-$HOME/.local/state}/nimbo/matugen_colors.lua"
    if [[ ! -f "$color_file" ]]; then
        color_file="${XDG_STATE_HOME:-$HOME/.local/state}/nimbo/accent-override.json"
    fi
    if [[ ! -f "$color_file" ]]; then
        color_file="${XDG_CONFIG_HOME:-$HOME/.config}/nimbo/accent-override.json"
    fi
    local nimbo_conf="${XDG_CONFIG_HOME:-$HOME/.config}/nimbo/nimbo.conf"
    [[ -f "$nimbo_conf" ]] || nimbo_conf="${XDG_CONFIG_HOME:-$HOME/.config}/nimbo/defaults.conf"
    local raw_fetch_logo=""
    if [[ -f "$nimbo_conf" ]]; then
        raw_fetch_logo=$(sed -n 's/^[[:space:]]*fetch_logo[[:space:]]*=[[:space:]]*//p' "$nimbo_conf" 2>/dev/null | tail -n1)
        raw_fetch_logo="${raw_fetch_logo%\"}"
        raw_fetch_logo="${raw_fetch_logo#\"}"
        raw_fetch_logo="${raw_fetch_logo#"${raw_fetch_logo%%[![:space:]]*}"}"
        raw_fetch_logo="${raw_fetch_logo%"${raw_fetch_logo##*[![:space:]]}"}"
    fi
    [[ -n "$raw_fetch_logo" ]] || raw_fetch_logo="~/.config/fastfetch/nimbo-emblem.png"

    local nimbo_logo="$raw_fetch_logo"
    if [[ "$nimbo_logo" == "~/"* ]]; then
        nimbo_logo="$HOME/${nimbo_logo#~/}"
    elif [[ "$nimbo_logo" == '$HOME/'* ]]; then
        nimbo_logo="$HOME/${nimbo_logo#\$HOME/}"
    fi
    if [[ "$raw_fetch_logo" == "~/.config/fastfetch/nimbo-emblem.png" && ! -f "$nimbo_logo" ]]; then
        nimbo_logo="${XDG_CONFIG_HOME:-$HOME/.config}/fastfetch/nimbo-emblem.png"
        [[ -f "$nimbo_logo" ]] || nimbo_logo="${XDG_CONFIG_HOME:-$HOME/.config}/fastfetch/nimbo.png"
    fi
    local config_path="${XDG_CACHE_HOME:-$HOME/.cache}/nimbo/fastfetch.jsonc"
    mkdir -p "${config_path:h}" 2>/dev/null
    
    # Only rebuild the config if the Nimbo/Matugen colors, config, or logo changed, or the config is missing
    if [[ ! -f "$config_path" || ( -f "$nimbo_conf" && "$nimbo_conf" -nt "$config_path" ) || ( -f "$color_file" && "$color_file" -nt "$config_path" ) || ( -f "$nimbo_logo" && "$nimbo_logo" -nt "$config_path" ) ]]; then
        
        # Extract analogous cool tones (compatible with both Lua and JSON formats)
        local c_blue=$(grep -Eo '"?blue"?\s*[:=]\s*"#[0-9a-fA-F]{6}"' "$color_file" 2>/dev/null | grep -Eo '#[0-9a-fA-F]{6}' | head -n1)
        c_blue=${c_blue:-"#89b4fa"}
        
        local c_sapphire=$(grep -Eo '"?sapphire"?\s*[:=]\s*"#[0-9a-fA-F]{6}"' "$color_file" 2>/dev/null | grep -Eo '#[0-9a-fA-F]{6}' | head -n1)
        c_sapphire=${c_sapphire:-"#74c7ec"}
        
        local c_teal=$(grep -Eo '"?teal"?\s*[:=]\s*"#[0-9a-fA-F]{6}"' "$color_file" 2>/dev/null | grep -Eo '#[0-9a-fA-F]{6}' | head -n1)
        c_teal=${c_teal:-"#94e2d5"}
        
        local c_mauve=$(grep -Eo '"?mauve"?\s*[:=]\s*"#[0-9a-fA-F]{6}"' "$color_file" 2>/dev/null | grep -Eo '#[0-9a-fA-F]{6}' | head -n1)
        c_mauve=${c_mauve:-"#cba6f7"}
        
        local c_text=$(grep -Eo '"?text"?\s*[:=]\s*"#[0-9a-fA-F]{6}"' "$color_file" 2>/dev/null | grep -Eo '#[0-9a-fA-F]{6}' | head -n1)
        c_text=${c_text:-"#cdd6f4"}

        # Extract a full rainbow palette
        local palette_hexes=()
        for col in red peach yellow green sapphire mauve pink; do
            local val=$(grep -Eo "\"?$col\"?\s*[:=]\s*\"#[0-9a-fA-F]{6}\"" "$color_file" 2>/dev/null | grep -Eo '#[0-9a-fA-F]{6}' | head -n1)
            case $col in
                red) val=${val:-"#f38ba8"} ;;
                peach) val=${val:-"#fab387"} ;;
                yellow) val=${val:-"#f9e2af"} ;;
                green) val=${val:-"#a6e3a1"} ;;
                sapphire) val=${val:-"#74c7ec"} ;;
                mauve) val=${val:-"#cba6f7"} ;;
                pink) val=${val:-"#f5c2e7"} ;;
            esac
            palette_hexes+=("$val")
        done

        # Convert the hex codes into a printable string of ANSI truecolor circles
        local palette_str=""
        for hex in "${palette_hexes[@]}"; do
            hex="${hex//\#/}" # Strip the hash
            local r=$((16#${hex:0:2}))
            local g=$((16#${hex:2:2}))
            local b=$((16#${hex:4:2}))
            palette_str+="\\\\e[38;2;${r};${g};${b}m● \\\\e[0m"
        done

        local logo_block='"logo": { "type": "small", "padding": { "top": 1, "left": 2, "right": 3 } },'
        if [[ "$raw_fetch_logo" == "none" || "$raw_fetch_logo" == "off" ]]; then
            logo_block='"logo": { "type": "none" },'
        elif [[ "$raw_fetch_logo" == "os" || "$raw_fetch_logo" == "distro" || "$raw_fetch_logo" == "ascii" ]]; then
            logo_block='"logo": { "type": "small", "padding": { "top": 1, "left": 2, "right": 3 } },'
        elif [[ -f "$nimbo_logo" ]]; then
            local escaped_logo="${nimbo_logo//\\/\\\\}"
            escaped_logo="${escaped_logo//\"/\\\"}"
            logo_block="\"logo\": {
    \"type\": \"kitty\",
    \"source\": \"$escaped_logo\",
    \"width\": 18,
    \"padding\": {
      \"top\": 1,
      \"left\": 2,
      \"right\": 3
    }
  },"
        fi

        # Generate the dynamic Fastfetch configuration
        cat > "$config_path" <<EOF
{
  "\$schema": "https://github.com/fastfetch-cli/fastfetch/raw/master/doc/json_schema.json",
  $logo_block
  "display": {
    "separator": "  ",
    "color": {
      "separator": "$c_text"
    }
  },
  "modules": [
    "break",
    {
      "type": "title",
      "format": "{1}",
      "color": {
        "user": "$c_blue"
      }
    },
    "break",
    {
      "type": "os",
      "key": "󱄅 os ",
      "keyColor": "$c_blue"
    },
    {
      "type": "cpu",
      "key": " cpu",
      "keyColor": "$c_sapphire"
    },
    {
      "type": "memory",
      "key": "󰘚 ram",
      "keyColor": "$c_teal"
    },
    {
      "type": "shell",
      "key": " sh ",
      "keyColor": "$c_mauve"
    },
    "break",
    {
      "type": "command",
      "key": " ",
      "text": "echo -e '$palette_str'"
    }
  ]
}
EOF
    fi

    # Run Fastfetch instantly using the cached config (use Kitty protocol only in compatible terminals)
    if [[ "$raw_fetch_logo" == "none" || "$raw_fetch_logo" == "off" ]]; then
        fastfetch -c "$config_path" --logo-type none "$@"
    elif [[ -n "$KITTY_WINDOW_ID" || "$TERM" == "xterm-kitty" || "$TERM_PROGRAM" == "ghostty" || "$TERM_PROGRAM" == "WezTerm" ]]; then
        fastfetch -c "$config_path" "$@"
    else
        fastfetch -c "$config_path" --logo-type small "$@"
    fi
}

# ==============================================================================
# Execute on Interactive Startup
# ==============================================================================
if [[ -o interactive ]]; then
    [[ -f "${XDG_STATE_HOME:-$HOME/.local/state}/nimbo/sequences.txt" ]] && cat "${XDG_STATE_HOME:-$HOME/.local/state}/nimbo/sequences.txt"
    command -v fastfetch >/dev/null 2>&1 && fetch
fi

# User local binaries
export PATH="$HOME/.local/bin:$PATH"

# Autocompletado Nimbo (regenera caché solo si el binario es más reciente -> 0 forks en reposo)
if [[ -o interactive ]]; then
    _nimbo_cli_bin=""
    if [[ -x "$HOME/.local/bin/nimbo" ]]; then
        _nimbo_cli_bin="$HOME/.local/bin/nimbo"
    else
        rehash 2>/dev/null || true
        _nimbo_cli_bin="${commands[nimbo]:-}"
    fi
    if [[ -n "$_nimbo_cli_bin" ]]; then
        _nimbo_comp_cache="${XDG_CACHE_HOME:-$HOME/.cache}/nimbo/completions.zsh"
        if [[ ! -s "$_nimbo_comp_cache" || "$_nimbo_cli_bin" -nt "$_nimbo_comp_cache" ]]; then
            mkdir -p "${_nimbo_comp_cache:h}"
            "$_nimbo_cli_bin" completions zsh >| "${_nimbo_comp_cache}.tmp.$$" 2>/dev/null \
                && mv -f "${_nimbo_comp_cache}.tmp.$$" "$_nimbo_comp_cache" \
                || rm -f "${_nimbo_comp_cache}.tmp.$$"
        fi
        [[ -s "$_nimbo_comp_cache" ]] && source "$_nimbo_comp_cache"
    fi
    unset _nimbo_cli_bin _nimbo_comp_cache
fi

# bun
if [[ -d "$HOME/.bun" ]]; then
    [[ -s "$HOME/.bun/_bun" ]] && source "$HOME/.bun/_bun"
    export BUN_INSTALL="$HOME/.bun"
    export PATH="$BUN_INSTALL/bin:$PATH"
fi

# fnm
command -v fnm >/dev/null 2>&1 && eval "$(fnm env --use-on-cd)"

# Google Cloud SDK
[[ -f "$HOME/google-cloud-sdk/path.zsh.inc" ]] && . "$HOME/google-cloud-sdk/path.zsh.inc"
[[ -f "$HOME/google-cloud-sdk/completion.zsh.inc" ]] && . "$HOME/google-cloud-sdk/completion.zsh.inc"

# Zoxide & Prompt (Starship / Oh-My-Posh)
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init zsh)"
if command -v starship >/dev/null 2>&1; then
    eval "$(starship init zsh)"
elif command -v oh-my-posh >/dev/null 2>&1; then
    eval "$(oh-my-posh init zsh)"
fi
