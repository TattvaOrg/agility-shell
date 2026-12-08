#!/usr/bin/env bash
# =============================================================================
#  Agility Shell -- Shared Script Helpers
#  Arch-safe dependency auditing, multi-device helpers, and prebuilt fetcher.
# =============================================================================

REPO_URL="${REPO_URL:-https://github.com/TattvaOrg/agility-shell.git}"
RAW_BASE_URL="${RAW_BASE_URL:-https://raw.githubusercontent.com/TattvaOrg/agility-shell/main}"
SYSTEM_DATA="${SYSTEM_DATA:-/usr/share/agility-shell}"
SYSTEM_LIB="${SYSTEM_LIB:-/usr/lib/agility-shell}"
USER_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/agility-shell"
USER_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/agility-shell"
USER_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/agility-shell"

# -- Colours -------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BLUE='\033[0;34m'
BOLD='\033[1m'
DIM='\033[2m'
RESET='\033[0m'

info()    { echo -e "${CYAN}${BOLD}[agility]${RESET} $*"; }
success() { echo -e "${GREEN}${BOLD}[  ok  ]${RESET} $*"; }
warn()    { echo -e "${YELLOW}${BOLD}[ warn ]${RESET} $*"; }
error()   { echo -e "${RED}${BOLD}[ err  ]${RESET} $*" >&2; }
die()     { error "$*"; exit 1; }

# -- Banner --------------------------------------------------------------------
show_banner() {
    local subtitle="${1:-}"
    local common_dir
    common_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || echo "")"
    if [[ -n "$common_dir" && -f "$common_dir/banner.sh" ]]; then
        # shellcheck source=/dev/null
        source "$common_dir/banner.sh"
        show_agility_banner "$subtitle"
        return 0
    fi
    echo ""
    echo -e "                     ${CYAN}${BOLD}Agility Shell${RESET} ${BLUE}--${RESET} ${BOLD}${subtitle}${RESET}"
    echo ""
}

# -- Interactive Prompting -----------------------------------------------------
has_tty() {
    [[ -t 0 ]] || { [[ -r /dev/tty && -w /dev/tty ]] && (: < /dev/tty) 2>/dev/null; }
}

prompt_user() {
    local prompt_msg="$1"
    local var_name="$2"
    local default_val="${3:-}"

    local input=""
    if [[ "${AGL_NONINTERACTIVE:-false}" == "true" ]]; then
        input="$default_val"
    elif [[ -t 0 ]]; then
        read -rp "$prompt_msg" input || true
    elif [[ -r /dev/tty ]] && (: < /dev/tty) 2>/dev/null; then
        read -rp "$prompt_msg" input < /dev/tty 2>/dev/tty || true
    else
        input="$default_val"
    fi
    input="${input:-$default_val}"
    printf -v "$var_name" '%s' "$input"
}

# -- System / Privilege / Service Helpers --------------------------------------
check_arch() {
    if ! command -v pacman &>/dev/null; then
        die "This script is designed for Arch-based Linux distributions (pacman not found)."
    fi
}

check_not_root() {
    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        die "Please run this script as a regular user (sudo/doas will be prompted when required)."
    fi
}

PRIV_CMD=""
detect_priv_cmd() {
    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        PRIV_CMD=""
    elif command -v sudo &>/dev/null; then
        PRIV_CMD="sudo"
    elif command -v doas &>/dev/null; then
        PRIV_CMD="doas"
    else
        die "Neither 'sudo' nor 'doas' was found. Please install sudo or doas to modify system files."
    fi
}

run_priv() {
    if [[ -z "$PRIV_CMD" && "${EUID:-$(id -u)}" -ne 0 ]]; then
        detect_priv_cmd
    fi
    if [[ -n "$PRIV_CMD" ]]; then
        "$PRIV_CMD" "$@"
    else
        "$@"
    fi
}

has_systemd_user() {
    command -v systemctl &>/dev/null && systemctl --user show-environment &>/dev/null 2>&1
}

detect_arch() {
    local arch
    arch="$(uname -m)"
    case "$arch" in
        x86_64|amd64) echo "x86_64" ;;
        aarch64|arm64) echo "aarch64" ;;
        *) echo "$arch" ;;
    esac
}

get_aur_helper() {
    if command -v yay &>/dev/null; then
        echo "yay"
    elif command -v paru &>/dev/null; then
        echo "paru"
    fi
}

# -- Dependencies --------------------------------------------------------------
PACMAN_DEPS=(
    wayland
    quickshell
    pam
    qt6-5compat
    qt6-imageformats
    pipewire
    wireplumber
    libpulse
    playerctl
    pamixer
    brightnessctl
    upower
    swayidle
    networkmanager
    bluez
    bluez-utils
    matugen
    jq
    curl
    tar
    gzip
    socat
    psmisc
    pacman-contrib
    grim
    slurp
    wf-recorder
    cliphist
    wl-clipboard
    awww
    python
    python-pam
)

SOURCE_BUILD_DEPS=(
    base-devel
    git
    make
    gcc
    pkgconf
    rust
    cargo
)

AUR_DEPS=()

resolve_runtime_pacman_deps() {
    local deps=("${PACMAN_DEPS[@]}")
    # Include niri by default only if no supported Wayland compositor is installed
    if ! is_pkg_installed "niri" && ! is_pkg_installed "hyprland" && ! is_pkg_installed "sway"; then
        deps=("wayland" "niri" "${deps[@]:1}")
    fi
    printf '%s\n' "${deps[@]}"
}

is_pkg_installed() {
    local pkg="$1"
    # Allow rustup-managed toolchains without forcing Arch 'rust'/'cargo' packages
    if [[ "$pkg" == "rust" ]] && command -v rustc &>/dev/null; then
        return 0
    fi
    if [[ "$pkg" == "cargo" ]] && command -v cargo &>/dev/null; then
        return 0
    fi
    if pacman -Qq "$pkg" &>/dev/null; then
        return 0
    fi
    if pacman -T "$pkg" &>/dev/null; then
        return 0
    fi
    # Never treat group names like base-devel as binaries via command -v
    if [[ "$pkg" != "base-devel" ]] && command -v "$pkg" &>/dev/null; then
        return 0
    fi
    return 1
}

OUTDATED_PACMAN_CACHE=""
OUTDATED_AUR_CACHE=""
OUTDATED_CACHE_LOADED=false

load_outdated_cache() {
    if [[ "$OUTDATED_CACHE_LOADED" == "true" ]]; then
        return 0
    fi

    # checkupdates uses a temporary sync DB and NEVER modifies /var/lib/pacman/sync,
    # avoiding partial-upgrade database corruption on rolling-release Arch systems.
    if command -v checkupdates &>/dev/null; then
        OUTDATED_PACMAN_CACHE="$(checkupdates 2>/dev/null || true)"
    else
        OUTDATED_PACMAN_CACHE="$(pacman -Qu 2>/dev/null || true)"
    fi

    local aur_helper
    aur_helper="$(get_aur_helper)"
    if [[ -n "$aur_helper" && ${#AUR_DEPS[@]} -gt 0 ]]; then
        OUTDATED_AUR_CACHE="$("$aur_helper" -Qua 2>/dev/null || true)"
    fi

    OUTDATED_CACHE_LOADED=true
}

reset_outdated_cache() {
    OUTDATED_PACMAN_CACHE=""
    OUTDATED_AUR_CACHE=""
    OUTDATED_CACHE_LOADED=false
}

get_pkg_update_info() {
    local pkg="$1"
    load_outdated_cache
    local line=""
    if [[ -n "$OUTDATED_PACMAN_CACHE" ]]; then
        line="$(printf '%s\n' "$OUTDATED_PACMAN_CACHE" | grep -m1 -E "^${pkg} " || true)"
    fi
    if [[ -z "$line" && -n "$OUTDATED_AUR_CACHE" ]]; then
        line="$(printf '%s\n' "$OUTDATED_AUR_CACHE" | grep -m1 -E "^${pkg} " || true)"
    fi
    echo "$line"
}

is_pkg_outdated() {
    local pkg="$1"
    [[ -n "$(get_pkg_update_info "$pkg")" ]]
}

# Install or upgrade specific Arch packages without forcing a full system upgrade.
# 1. If only installing missing packages, try `pacman -S --needed` without `-Sy` first.
# 2. If needed (or updating specific outdated packages), try `pacman -Sy --needed`.
# 3. If pacman rejects due to shared-library/soname conflicts (e.g. openssl),
#    explain why and instruct the user to run `sudo pacman -Syu` then rerun.
# Return codes:
#   0 = succeeded
#   1 = failed (fatal / missing required packages)
#   2 = conflicted while updating optional/already-installed packages (safe to continue)
pacman_install_targeted() {
    local mode="${1:-missing}" # "missing" or "upgrade"
    shift || true
    local targets=("$@")
    if [[ ${#targets[@]} -eq 0 ]]; then
        return 0
    fi

    local base_flags=(--needed)
    if [[ "${AGL_NONINTERACTIVE:-false}" == "true" ]] || ! has_tty; then
        base_flags+=(--noconfirm)
    fi

    local log_file rc=0
    log_file="$(mktemp)"

    # Fast, zero-side-effect attempt when installing missing packages from current DB
    if [[ "$mode" == "missing" ]]; then
        info "Installing missing packages (${targets[*]}) without full system upgrade..."
        if run_priv pacman -S "${base_flags[@]}" "${targets[@]}" 2>&1 | tee "$log_file"; then
            rm -f "$log_file"
            reset_outdated_cache
            return 0
        fi
        warn "Could not install from local package cache alone; trying targeted sync for (${targets[*]})..."
    else
        info "Updating selected Agility Shell dependencies (${targets[*]})..."
    fi

    if run_priv pacman -Sy "${base_flags[@]}" "${targets[@]}" 2>&1 | tee "$log_file"; then
        rm -f "$log_file"
        reset_outdated_cache
        return 0
    fi

    echo
    if grep -qiE "could not satisfy dependencies|breaks dependency|conflicting|failed to prepare transaction" "$log_file"; then
        error "Pacman could not update/install (${targets[*]}) on its own due to a shared-library dependency conflict."
        echo -e "  ${BOLD}Why this happened:${RESET}"
        echo -e "    Updating just these specific packages requires a newer system library (such as ${CYAN}openssl / libcrypto.so${RESET})"
        echo -e "    that other already-installed packages on your system still depend on."
        echo -e "  ${BOLD}How to fix it:${RESET}"
        echo -e "    Run a full system upgrade in your terminal, then re-run this script:"
        echo -e "      ${CYAN}sudo pacman -Syu${RESET}"
    else
        error "Pacman failed while installing/updating (${targets[*]})."
        echo -e "  ${BOLD}How to fix it:${RESET}"
        echo -e "    Try syncing your system in your terminal and then re-running this script:"
        echo -e "      ${CYAN}sudo pacman -Syu${RESET}"
    fi
    echo

    rm -f "$log_file"
    if [[ "$mode" == "upgrade" ]]; then
        return 2
    fi
    return 1
}

ensure_aur_helper() {
    local existing
    existing="$(get_aur_helper)"
    if [[ -n "$existing" ]]; then
        success "$existing is already installed."
        return 0
    fi

    info "AUR helper not found -- installing yay from AUR..."
    pacman_install_targeted "missing" git base-devel || die "Please run 'sudo pacman -Syu' and re-run this script."

    local tmp
    tmp="$(mktemp -d)"
    git clone https://aur.archlinux.org/yay.git "$tmp/yay"
    (cd "$tmp/yay" && makepkg -si --noconfirm)
    rm -rf "$tmp"
    success "yay installed."
}

check_and_install_source_deps() {
    info "Verifying build dependencies required for compiling from source..."
    local missing_src=()
    local pkg
    for pkg in "${SOURCE_BUILD_DEPS[@]}"; do
        if ! is_pkg_installed "$pkg"; then
            missing_src+=("$pkg")
        fi
    done

    if [[ ${#missing_src[@]} -gt 0 ]]; then
        info "Installing missing build dependencies: ${missing_src[*]}..."
        pacman_install_targeted "missing" "${missing_src[@]}" || die "Missing build dependencies could not be installed. Run 'sudo pacman -Syu' and re-run."
        success "Build dependencies installed."
    else
        success "All build dependencies are present."
    fi
}

# -- Prebuilt Binary Fetcher ---------------------------------------------------
download_and_extract_prebuilt() {
    local target_dir="$1"
    local tag="${2:-}"
    local allow_local_target="${3:-false}"
    local arch
    arch="$(detect_arch)"

    case "$arch" in
        x86_64|aarch64) ;;
        *)
            warn "Architecture '$arch' does not have official prebuilt binaries."
            return 1
            ;;
    esac

    if [[ "$allow_local_target" == "true" && -x "$target_dir/target/release/agilityd" && -x "$target_dir/target/release/agl" ]]; then
        success "Using freshly built release binaries in target/release."
        return 0
    fi

    if [[ -x "$target_dir/bin/agilityd" && -x "$target_dir/bin/agl" ]]; then
        mkdir -p "$target_dir/target/release"
        cp -f "$target_dir/bin/agilityd" "$target_dir/target/release/"
        cp -f "$target_dir/bin/agl" "$target_dir/target/release/"
        chmod +x "$target_dir/target/release/agilityd" "$target_dir/target/release/agl" 2>/dev/null || true
        success "Prebuilt release binaries detected in bin/ and staged to target/release."
        return 0
    fi

    local tarball_name="agility-shell-${arch}-linux.tar.gz"
    local base_url="https://github.com/TattvaOrg/agility-shell/releases"
    local download_url=""
    local checksum_url=""
    local download_success=false
    local tmp_dir
    tmp_dir="$(mktemp -d)"

    if [[ -n "$tag" && "$tag" != "latest" ]]; then
        local tag_ref="$tag"
        local clean_tag="${tag_ref#v}"
        local v_tag="v$clean_tag"
        local t
        for t in "$tag_ref" "$v_tag" "$clean_tag"; do
            download_url="${base_url}/download/${t}/${tarball_name}"
            checksum_url="${base_url}/download/${t}/${tarball_name}.sha256"
            info "Fetching prebuilt release binaries for ${arch} (tag: ${t})..."
            if curl -f -sSL -L "$download_url" -o "$tmp_dir/$tarball_name" 2>/dev/null; then
                download_success=true
                break
            fi
        done
    fi

    if [[ "$download_success" == "false" ]]; then
        download_url="${base_url}/latest/download/${tarball_name}"
        checksum_url="${base_url}/latest/download/${tarball_name}.sha256"
        info "Fetching prebuilt release binaries for ${arch} (latest release)..."
        info "URL: $download_url"
        if curl -f -sSL -L "$download_url" -o "$tmp_dir/$tarball_name"; then
            download_success=true
        fi
    fi

    if [[ "$download_success" == "false" ]]; then
        warn "Could not download prebuilt release binaries from GitHub Releases."
        rm -rf "$tmp_dir"
        return 1
    fi

    if curl -f -sSL -L "$checksum_url" -o "$tmp_dir/${tarball_name}.sha256" 2>/dev/null; then
        info "Verifying SHA256 checksum..."
        local expected_sha actual_sha
        expected_sha="$(awk '{print $1}' "$tmp_dir/${tarball_name}.sha256" | head -n 1)"
        actual_sha="$(sha256sum "$tmp_dir/$tarball_name" | awk '{print $1}')"
        if [[ -n "$expected_sha" && "$expected_sha" != "$actual_sha" ]]; then
            warn "SHA256 checksum mismatch! Expected: $expected_sha, got: $actual_sha"
            rm -rf "$tmp_dir"
            return 1
        fi
        success "SHA256 checksum verified."
    fi

    mkdir -p "$target_dir/target/release"
    info "Extracting prebuilt binaries to $target_dir/target/release..."
    tar -xzf "$tmp_dir/$tarball_name" -C "$target_dir/target/release"
    chmod +x "$target_dir/target/release/agilityd" "$target_dir/target/release/agl" 2>/dev/null || true
    rm -rf "$tmp_dir"

    if [[ -x "$target_dir/target/release/agilityd" && -x "$target_dir/target/release/agl" ]]; then
        success "Prebuilt release binaries (agilityd, agl) ready."
        return 0
    fi

    warn "Extracted binaries not found or not executable."
    return 1
}

# -- User Configuration Seeding ------------------------------------------------
seed_user_configuration() {
    local fallback_src_dir="${1:-}"
    info "Setting up user configuration and state directories..."
    mkdir -p "$USER_CONFIG/config" "$USER_CONFIG/custom_style" "$USER_STATE"

    local src_data="$SYSTEM_DATA"
    if [[ ! -d "$src_data" && -n "$fallback_src_dir" ]]; then
        src_data="$fallback_src_dir"
    fi

    if [[ ! -f "$USER_CONFIG/config/config.json" && -f "$src_data/config/config.json" ]]; then
        cp "$src_data/config/config.json" "$USER_CONFIG/config/config.json"
        info "Seeded default config.json"
    fi

    if [[ ! -f "$USER_CONFIG/config/suits.json" && -f "$src_data/config/suits.json" ]]; then
        cp "$src_data/config/suits.json" "$USER_CONFIG/config/suits.json"
        info "Seeded default suits.json"
    fi

    if [[ -d "$USER_CONFIG/style" ]]; then
        local f base_f
        for f in "$USER_CONFIG/style"/*.css; do
            [[ -f "$f" ]] || continue
            base_f="$(basename "$f")"
            if [[ ! -f "$USER_CONFIG/custom_style/$base_f" ]]; then
                cp "$f" "$USER_CONFIG/custom_style/$base_f"
            fi
        done
        rm -rf "$USER_CONFIG/style"
    fi

    local tpl
    for tpl in border.css font.css color.css README.md; do
        if [[ ! -f "$USER_CONFIG/custom_style/$tpl" && -f "$src_data/custom_style/$tpl" ]]; then
            cp "$src_data/custom_style/$tpl" "$USER_CONFIG/custom_style/$tpl"
        fi
    done

    if [[ -d "$USER_CONFIG/custom_style" ]]; then
        [[ -f "$USER_CONFIG/custom_style/border.css" && -f "$USER_CONFIG/custom_style/borders.css" ]] && rm -f "$USER_CONFIG/custom_style/borders.css"
        [[ -f "$USER_CONFIG/custom_style/font.css" && -f "$USER_CONFIG/custom_style/fonts.css" ]] && rm -f "$USER_CONFIG/custom_style/fonts.css"
    fi

    if [[ -f "$src_data/config/niri.kdl" ]]; then
        if [[ ! -f "$USER_CONFIG/config/niri.kdl" ]]; then
            cp "$src_data/config/niri.kdl" "$USER_CONFIG/config/niri.kdl"
            info "Seeded default niri.kdl configuration."
        elif grep -q '~/.config/agility-shell/start.sh' "$USER_CONFIG/config/niri.kdl"; then
            sed -i 's|spawn-at-startup "bash" "-c" "~/.config/agility-shell/start.sh"|spawn-at-startup "bash" "-c" "systemctl --user is-active --quiet agility-shell.service \|\| exec agility-shell"|g' "$USER_CONFIG/config/niri.kdl"
            info "Migrated startup command in existing niri.kdl while preserving all custom keybindings."
        fi
    fi

    if [[ -d "$USER_CONFIG/quickshell" ]]; then
        info "Cleaning obsolete local quickshell code tree from $USER_CONFIG/quickshell..."
        rm -rf "$USER_CONFIG/quickshell"
    fi

    success "User configuration verified."
}
