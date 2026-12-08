#!/usr/bin/env bash
# =============================================================================
#  Agility Shell -- Installer
#  Arch-based Linux - Distributed System-Wide Installation
# =============================================================================

set -euo pipefail

SCRIPT_SRC="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
REPO_ROOT=""
if [[ -n "$SCRIPT_SRC" && "$SCRIPT_SRC" != "bash" && "$SCRIPT_SRC" != "sh" && "$SCRIPT_SRC" != "/dev/stdin" && -f "$SCRIPT_SRC" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_SRC")" 2>/dev/null && pwd || echo "")"
    REPO_ROOT="$(cd "$SCRIPT_DIR/.." 2>/dev/null && pwd || echo "")"
fi

COMMON_TMP=""
cleanup_common_tmp() {
    if [[ -n "$COMMON_TMP" && -d "$COMMON_TMP" ]]; then
        rm -rf "$COMMON_TMP"
    fi
}
trap cleanup_common_tmp EXIT

if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/common.sh" ]]; then
    # shellcheck source=./common.sh
    source "$SCRIPT_DIR/common.sh"
else
    COMMON_TMP="$(mktemp -d)"
    curl -fsSL "https://raw.githubusercontent.com/TattvaOrg/agility-shell/main/scripts/common.sh" -o "$COMMON_TMP/common.sh"
    # shellcheck source=/dev/null
    source "$COMMON_TMP/common.sh"
fi

IS_LOCAL_REPO=false
LOCAL_SRC_DIR=""
if [[ -n "$REPO_ROOT" && -f "$REPO_ROOT/Makefile" && -d "$REPO_ROOT/quickshell" ]] && [[ -f "$REPO_ROOT/Cargo.toml" || -f "$REPO_ROOT/bin/agilityd" ]]; then
    IS_LOCAL_REPO=true
    LOCAL_SRC_DIR="$REPO_ROOT"
elif [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/Makefile" && -d "$SCRIPT_DIR/quickshell" ]] && [[ -f "$SCRIPT_DIR/Cargo.toml" || -f "$SCRIPT_DIR/bin/agilityd" ]]; then
    IS_LOCAL_REPO=true
    LOCAL_SRC_DIR="$SCRIPT_DIR"
fi

show_banner "Installer"

# -- Dependency Doctor (Step-by-Step) -----------------------------------------
test_and_install_deps_step_by_step() {
    local standalone="${1:-true}"
    echo
    echo -e "${BOLD}${CYAN}+================================================+${RESET}"
    echo -e "${BOLD}${CYAN}|      Agility Shell - Dependency Doctor         |${RESET}"
    echo -e "${BOLD}${CYAN}+================================================+${RESET}"
    echo -e "Auditing required dependencies without partial upgrades..."
    echo

    check_arch
    detect_priv_cmd
    load_outdated_cache

    local missing_count=0
    local outdated_count=0
    local approved_missing=()
    local approved_outdated=()
    local approved_aur=()

    mapfile -t runtime_deps < <(resolve_runtime_pacman_deps)

    echo -e "${BOLD}--- [1/2] Official Arch Pacman Packages ---${RESET}"
    local pkg
    for pkg in "${runtime_deps[@]}"; do
        if ! is_pkg_installed "$pkg"; then
            missing_count=$(( missing_count + 1 ))
            echo -e "  ${YELLOW}[ miss ]${RESET} ${BOLD}${pkg}${RESET} (not installed)"
            prompt_user "         -> Install '${pkg}'? [Y/n]: " inst_choice "y"
            case "$inst_choice" in
                [nN]|[nN][oO])
                    echo -e "         ${DIM:-}Skipped ${pkg}.${RESET}"
                    ;;
                *)
                    approved_missing+=("$pkg")
                    ;;
            esac
        elif is_pkg_outdated "$pkg"; then
            outdated_count=$(( outdated_count + 1 ))
            local up_info
            up_info="$(get_pkg_update_info "$pkg")"
            echo -e "  ${YELLOW}[ update ]${RESET} ${BOLD}${pkg}${RESET} (outdated: ${up_info})"
            prompt_user "         -> Update '${pkg}'? [Y/n]: " upd_choice "y"
            case "$upd_choice" in
                [nN]|[nN][oO])
                    echo -e "         ${DIM:-}Skipped update for ${pkg}.${RESET}"
                    ;;
                *)
                    approved_outdated+=("$pkg")
                    ;;
            esac
        else
            echo -e "  ${GREEN}[  ok  ]${RESET} ${pkg} (up to date)"
        fi
    done

    if [[ ${#approved_missing[@]} -gt 0 ]]; then
        echo
        if pacman_install_targeted "missing" "${approved_missing[@]}"; then
            success "Missing pacman dependencies installed."
        else
            die "Required dependencies could not be installed. Run 'sudo pacman -Syu' and re-run this script."
        fi
    fi

    if [[ ${#approved_outdated[@]} -gt 0 ]]; then
        echo
        local up_rc=0
        set +e
        pacman_install_targeted "upgrade" "${approved_outdated[@]}"
        up_rc=$?
        set -e
        if [[ "$up_rc" -eq 0 ]]; then
            success "Selected dependency updates installed."
        elif [[ "$up_rc" -eq 2 ]]; then
            warn "Skipped conflicting package updates; existing installed versions remain intact."
        fi
    fi

    echo
    echo -e "${BOLD}--- [2/2] AUR Packages ---${RESET}"
    local aur_helper
    aur_helper="$(get_aur_helper)"

    if [[ ${#AUR_DEPS[@]} -eq 0 ]]; then
        echo -e "  ${GREEN}[  ok  ]${RESET} No external AUR packages required."
    else
        for pkg in "${AUR_DEPS[@]}"; do
            if ! is_pkg_installed "$pkg"; then
                missing_count=$(( missing_count + 1 ))
                echo -e "  ${YELLOW}[ miss ]${RESET} ${BOLD}${pkg}${RESET} (AUR package - not installed)"
                if [[ -z "$aur_helper" ]]; then
                    warn "AUR helper (yay or paru) is required to install ${pkg}."
                    prompt_user "         -> Install yay from AUR now? [Y/n]: " yay_choice "y"
                    case "$yay_choice" in
                        [yY]|[yY][eE][sS]|"")
                            ensure_aur_helper
                            aur_helper="$(get_aur_helper)"
                            ;;
                        *)
                            warn "Cannot install ${pkg} without an AUR helper."
                            continue
                            ;;
                    esac
                fi

                prompt_user "         -> Install '${pkg}' using ${aur_helper}? [Y/n]: " aur_choice "y"
                case "$aur_choice" in
                    [nN]|[nN][oO])
                        echo -e "         ${DIM:-}Skipped ${pkg}.${RESET}"
                        ;;
                    *)
                        approved_aur+=("$pkg")
                        ;;
                esac
            elif is_pkg_outdated "$pkg"; then
                outdated_count=$(( outdated_count + 1 ))
                local up_info
                up_info="$(get_pkg_update_info "$pkg")"
                echo -e "  ${YELLOW}[ update ]${RESET} ${BOLD}${pkg}${RESET} (AUR package outdated: ${up_info})"
                prompt_user "         -> Update '${pkg}' using ${aur_helper}? [Y/n]: " aur_upd_choice "y"
                case "$aur_upd_choice" in
                    [nN]|[nN][oO])
                        echo -e "         ${DIM:-}Skipped update for ${pkg}.${RESET}"
                        ;;
                    *)
                        approved_aur+=("$pkg")
                        ;;
                esac
            else
                echo -e "  ${GREEN}[  ok  ]${RESET} ${pkg} (up to date)"
            fi
        done

        if [[ ${#approved_aur[@]} -gt 0 && -n "$aur_helper" ]]; then
            info "Installing/updating approved AUR packages via ${aur_helper}..."
            if "$aur_helper" -Syu --needed "${approved_aur[@]}"; then
                success "AUR packages updated."
            else
                error "Failed to update AUR packages: ${approved_aur[*]}"
            fi
        fi
    fi

    # Re-evaluate final counts after transaction
    reset_outdated_cache
    load_outdated_cache
    missing_count=0
    outdated_count=0
    for pkg in "${runtime_deps[@]}" ${AUR_DEPS[@]+"${AUR_DEPS[@]}"}; do
        if ! is_pkg_installed "$pkg"; then
            missing_count=$(( missing_count + 1 ))
        elif is_pkg_outdated "$pkg"; then
            outdated_count=$(( outdated_count + 1 ))
        fi
    done

    echo
    echo -e "${BOLD}--------------------------------------------------${RESET}"
    if [[ "$missing_count" -eq 0 && "$outdated_count" -eq 0 ]]; then
        success "All dependencies are satisfied and up to date!"
    elif [[ "$missing_count" -eq 0 ]]; then
        warn "$outdated_count dependency/dependencies have newer versions available (a full 'sudo pacman -Syu' will update them safely)."
    else
        warn "$missing_count missing and $outdated_count outdated dependency/dependencies remain."
    fi
    echo

    if [[ "$standalone" == "true" ]]; then
        if [[ "$missing_count" -eq 0 ]]; then
            prompt_user "  All required dependencies are present! Would you like to install/update Agility Shell now? [Y/n]: " install_now "y"
            case "$install_now" in
                [yY]|[yY][eE][sS]|"")
                    echo
                    main_menu_choice
                    ;;
                *)
                    echo
                    info "You can install Agility Shell whenever you are ready using:"
                    echo -e "    ${CYAN}curl -fsSL https://raw.githubusercontent.com/TattvaOrg/agility-shell/main/install.sh | bash${RESET}"
                    echo
                    ;;
            esac
        else
            info "You can re-run the dependency checker at any time using:"
            echo -e "    ${CYAN}curl -fsSL https://raw.githubusercontent.com/TattvaOrg/agility-shell/main/install.sh | bash -s -- --deps${RESET}"
            echo
            info "Once dependencies are installed, install the shell using:"
            echo -e "    ${CYAN}curl -fsSL https://raw.githubusercontent.com/TattvaOrg/agility-shell/main/install.sh | bash${RESET}"
            echo
        fi
    fi
}

check_and_install_deps() {
    local check_outdated="${1:-false}"
    info "Checking required runtime dependencies..."

    local missing_pacman=()
    local outdated_pacman=()
    local missing_aur=()
    local outdated_aur=()
    local pkg

    mapfile -t runtime_deps < <(resolve_runtime_pacman_deps)

    if [[ "$check_outdated" == "true" ]]; then
        load_outdated_cache
    fi

    for pkg in "${runtime_deps[@]}"; do
        if ! is_pkg_installed "$pkg"; then
            missing_pacman+=("$pkg")
        elif [[ "$check_outdated" == "true" ]] && is_pkg_outdated "$pkg"; then
            outdated_pacman+=("$pkg")
        fi
    done

    for pkg in ${AUR_DEPS[@]+"${AUR_DEPS[@]}"}; do
        if ! is_pkg_installed "$pkg"; then
            missing_aur+=("$pkg")
        elif [[ "$check_outdated" == "true" ]] && is_pkg_outdated "$pkg"; then
            outdated_aur+=("$pkg")
        fi
    done

    local need_aur_helper=false
    if [[ (${#missing_aur[@]} -gt 0 || ${#outdated_aur[@]} -gt 0) && -z "$(get_aur_helper)" ]]; then
        need_aur_helper=true
    fi

    if [[ ${#missing_pacman[@]} -eq 0 && ${#outdated_pacman[@]} -eq 0 && ${#missing_aur[@]} -eq 0 && ${#outdated_aur[@]} -eq 0 && "$need_aur_helper" == "false" ]]; then
        success "All required dependencies are installed."
        return 0
    fi

    # Fast path for missing-only checks (e.g. during updates)
    if [[ ${#missing_pacman[@]} -gt 0 ]]; then
        echo
        warn "Missing required dependencies detected: ${missing_pacman[*]}"
        prompt_user "  Install missing dependencies now? [Y/n]: " miss_choice "y"
        case "$miss_choice" in
            [nN]|[nN][oO])
                warn "Skipped installing missing dependencies."
                ;;
            *)
                pacman_install_targeted "missing" "${missing_pacman[@]}" || die "Missing dependencies could not be installed. Run 'sudo pacman -Syu' and re-run."
                success "Missing dependencies installed."
                ;;
        esac
    fi

    if [[ "$check_outdated" == "true" && ${#outdated_pacman[@]} -gt 0 ]]; then
        echo
        info "Optional dependency updates available: ${outdated_pacman[*]}"
        prompt_user "  Try updating these specific packages now? [y/N]: " upd_choice "n"
        case "$upd_choice" in
            [yY]|[yY][eE][sS])
                pacman_install_targeted "upgrade" "${outdated_pacman[@]}" || warn "Continuing with existing installed dependency versions."
                ;;
            *)
                info "Keeping existing installed dependency versions."
                ;;
        esac
    fi

    if [[ ${#missing_aur[@]} -gt 0 || (${#outdated_aur[@]} -gt 0 && "$check_outdated" == "true") ]]; then
        if [[ "$need_aur_helper" == "true" ]]; then
            ensure_aur_helper
        fi
        local aur_helper
        aur_helper="$(get_aur_helper)"
        local aur_targets=("${missing_aur[@]}")
        [[ "$check_outdated" == "true" ]] && aur_targets+=("${outdated_aur[@]}")
        if [[ ${#aur_targets[@]} -gt 0 && -n "$aur_helper" ]]; then
            info "Installing AUR packages via $aur_helper (${aur_targets[*]})..."
            "$aur_helper" -S --needed "${aur_targets[@]}" || warn "AUR dependency installation had errors."
        fi
    fi
}

# -- Scan and Remove Old Shell from User Config & System -----------------------
scan_and_remove_old_shell() {
    local xdg_data="${XDG_DATA_HOME:-$HOME/.local/share}"
    local xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
    local local_bin="$HOME/.local/bin"

    local has_old_shell=false
    if [[ -f "$USER_CONFIG/main.py" || -f "$USER_CONFIG/bar.py" || -d "$USER_CONFIG/bar_widgets" || -d "$USER_CONFIG/venv" || -d "$USER_CONFIG/services" ]]; then
        has_old_shell=true
    fi
    if [[ -f "/usr/bin/agl" ]]; then
        if ! file -b "/usr/bin/agl" 2>/dev/null | grep -q "ELF" || [[ ! -f "/usr/bin/agilityd" ]]; then
            has_old_shell=true
        fi
    fi
    if [[ -f "$SYSTEM_DATA/main.py" || -f "$SYSTEM_DATA/bar.py" ]]; then
        has_old_shell=true
    fi
    if [[ -f "$local_bin/agility-shell" || -f "$local_bin/agl" || -L "$local_bin/agility-shell" || -L "$local_bin/agl" ]]; then
        has_old_shell=true
    fi
    if [[ -f "/usr/local/bin/agility-shell" || -f "/usr/local/bin/agl" || -L "/usr/local/bin/agility-shell" || -L "/usr/local/bin/agl" ]]; then
        has_old_shell=true
    fi
    if [[ -f "$xdg_cfg/systemd/user/agility-shell.service" ]]; then
        has_old_shell=true
    fi

    if [[ "$has_old_shell" == "true" ]]; then
        echo
        info "Scanning system and $USER_CONFIG for legacy shell components..."
        warn "Legacy shell components detected!"
        info "Cleaning legacy shell components and transitioning to native architecture..."

        if [[ -d "$USER_CONFIG" ]]; then
            local timestamp
            timestamp="$(date +%Y%m%d_%H%M%S)"
            local backup_dir="$xdg_cfg/agility-shell.backup-$timestamp"

            info "Creating safety backup of user configurations at $backup_dir..."
            cp -r "$USER_CONFIG" "$backup_dir"
            success "Backup created at $backup_dir"

            info "Removing obsolete shell runtime files from $USER_CONFIG while preserving all user configurations..."
            rm -rf "$USER_CONFIG/main.py" "$USER_CONFIG/bar.py" "$USER_CONFIG/bar_widgets" \
                   "$USER_CONFIG/venv" "$USER_CONFIG/services" "$USER_CONFIG/desktop_applets" \
                   "$USER_CONFIG/windows" "$USER_CONFIG/utils" "$USER_CONFIG/snippets" \
                   "$USER_CONFIG/quickshell" "$USER_CONFIG/scripts" "$USER_CONFIG/agility-shell" \
                   "$USER_CONFIG/requirements.txt" "$USER_CONFIG/Makefile" "$USER_CONFIG/PKGBUILD" 2>/dev/null || true
            success "Preserved user configs. $USER_CONFIG now cleanly holds configurations only."
        fi

        if [[ -f "$local_bin/agility-shell" || -f "$local_bin/agl" || -L "$local_bin/agility-shell" || -L "$local_bin/agl" ]]; then
            info "Removing obsolete/shadowed binaries from $local_bin..."
            rm -f "$local_bin/agility-shell" "$local_bin/agl" "$local_bin/agilityd" 2>/dev/null || true
        fi
        if [[ -f "/usr/local/bin/agility-shell" || -f "/usr/local/bin/agl" || -L "/usr/local/bin/agility-shell" || -L "/usr/local/bin/agl" ]]; then
            info "Removing obsolete/shadowed binaries from /usr/local/bin..."
            run_priv rm -f "/usr/local/bin/agility-shell" "/usr/local/bin/agl" "/usr/local/bin/agilityd" 2>/dev/null || true
        fi

        if [[ -f "$xdg_cfg/systemd/user/agility-shell.service" ]]; then
            info "Removing obsolete $xdg_cfg/systemd/user/agility-shell.service override..."
            rm -f "$xdg_cfg/systemd/user/agility-shell.service" \
                  "$xdg_cfg/systemd/user/default.target.wants/agility-shell.service" \
                  "$xdg_cfg/systemd/user/graphical-session.target.wants/agility-shell.service" 2>/dev/null || true
            if has_systemd_user; then
                systemctl --user daemon-reload 2>/dev/null || true
            fi
        fi

        if [[ -f "/usr/bin/agl" ]]; then
            if ! file -b "/usr/bin/agl" 2>/dev/null | grep -q "ELF" || [[ ! -f "/usr/bin/agilityd" ]]; then
                info "Removing obsolete legacy /usr/bin/agl..."
                run_priv rm -f "/usr/bin/agl" 2>/dev/null || true
            fi
        fi

        if [[ -f "$SYSTEM_DATA/main.py" || -f "$SYSTEM_DATA/bar.py" ]]; then
            info "Cleaning legacy files from $SYSTEM_DATA..."
            run_priv rm -rf "$SYSTEM_DATA/main.py" "$SYSTEM_DATA/bar.py" "$SYSTEM_DATA/services" "$SYSTEM_DATA/bar_widgets" 2>/dev/null || true
        fi

        rm -f "$xdg_data/applications/minflair-"*.desktop 2>/dev/null || true
    fi
}

# -- Build and Install System Files --------------------------------------------
install_system_files() {
    local src_dir="$1"
    local method="${2:-make}"
    local from_source="${3:-false}"
    local tag="${4:-}"

    cd "$src_dir"

    local used_prebuilt=false
    if [[ "$from_source" == "false" ]]; then
        if download_and_extract_prebuilt "$src_dir" "$tag" "false"; then
            used_prebuilt=true
        else
            warn "Prebuilt release binaries could not be downloaded."
            echo ""
            prompt_user "  Would you like to compile Agility Shell from source using cargo? [y/N]: " compile_choice "n"
            case "$compile_choice" in
                [yY]|[yY][eE][sS])
                    info "Proceeding with source compilation..."
                    check_and_install_source_deps
                    ;;
                *)
                    die "Installation stopped: prebuilt binaries unavailable and source compilation declined."
                    ;;
            esac
        fi
    else
        info "Compiling Agility Shell from source as requested..."
        check_and_install_source_deps
    fi

    if [[ "$method" == "pacman" ]]; then
        info "Building native Arch pacman package (makepkg)..."
        makepkg -sf --noconfirm
        local pkg_file
        pkg_file="$(ls -t agility-shell-git-*.pkg.tar.* 2>/dev/null | head -n 1 || true)"
        if [[ -n "$pkg_file" && -f "$pkg_file" ]]; then
            info "Installing native Arch pacman package with overwrite protection ($pkg_file)..."
            run_priv pacman -U --needed --noconfirm --overwrite "*" "$pkg_file"
            success "Pacman package installed successfully."
        else
            warn "Built package file not found; falling back to direct system installation..."
            if [[ "$used_prebuilt" == "true" ]]; then
                run_priv make PREFIX="/usr" PREBUILT_DIR=target/release install-prebuilt
            else
                make build
                run_priv make PREFIX="/usr" PREBUILT_DIR=target/release install-prebuilt
            fi
        fi
    else
        if [[ "$used_prebuilt" == "true" ]]; then
            info "Installing prebuilt binaries and system files via Makefile..."
            run_priv make PREFIX="/usr" PREBUILT_DIR=target/release install-prebuilt
            success "System files and prebuilt release binaries installed to /usr/bin and /usr/share."
        else
            info "Compiling Next-Gen Rust binaries and installing via root Makefile..."
            make build
            run_priv make PREFIX="/usr" PREBUILT_DIR=target/release install-prebuilt
            success "System files and compiled binaries installed to /usr/bin and /usr/share."
        fi
    fi
}

# -- Compositor Integration ----------------------------------------------------
integrate_compositor() {
    local xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
    local include_path="$USER_CONFIG/config/niri.kdl"
    local display_include="$include_path"
    if [[ "$include_path" == "$HOME/"* ]]; then
        display_include="~/${include_path#"$HOME/"}"
    fi
    local include_line="include \"$display_include\""

    # 1. Niri integration (only if Niri is installed or its config dir exists)
    local niri_dirs=()
    if command -v niri &>/dev/null || pacman -Qq niri &>/dev/null || [[ -d "$xdg_cfg/niri" ]]; then
        niri_dirs+=("$xdg_cfg/niri")
    fi
    if [[ -d "$xdg_cfg/Lniri" || -f "$xdg_cfg/Lniri/config.kdl" ]]; then
        niri_dirs+=("$xdg_cfg/Lniri")
    fi

    local niri_config_dir
    for niri_config_dir in "${niri_dirs[@]}"; do
        local niri_config="$niri_config_dir/config.kdl"
        mkdir -p "$niri_config_dir"

        if [[ ! -f "$niri_config" ]]; then
            info "Creating clean base Niri config in $niri_config..."
            cat << 'BASE_NIRI_EOF' > "$niri_config"
// Niri Base Configuration
prefer-no-csd

input {
    keyboard {
        numlock
    }
    touchpad {
        tap
        natural-scroll
    }
}

binds {
    Mod+T { spawn "alacritty"; }
    Mod+Q { close-window; }
    Mod+Shift+E { quit; }
}
BASE_NIRI_EOF
        fi

        sed -i '/caffyne-shell/d' "$niri_config" 2>/dev/null || true

        if grep -qF '~/.config/agility-shell/start.sh' "$niri_config"; then
            info "Updating Niri startup command in $niri_config..."
            sed -i 's|spawn-at-startup "bash" "-c" "~/.config/agility-shell/start.sh"|spawn-at-startup "bash" "-c" "systemctl --user is-active --quiet agility-shell.service \|\| exec agility-shell"|g' "$niri_config"
        elif grep -qF 'command -v agility-shell' "$niri_config"; then
            info "Updating Niri startup command in $niri_config..."
            sed -i 's|spawn-at-startup "bash" "-c" "command -v agility-shell >/dev/null \&\& exec agility-shell \|\| exec ~/.config/agility-shell/start.sh"|spawn-at-startup "bash" "-c" "systemctl --user is-active --quiet agility-shell.service \|\| exec agility-shell"|g' "$niri_config"
        fi

        if ! grep -qF "$include_line" "$niri_config"; then
            info "Appending Agility Shell include to Niri config ($niri_config)..."
            echo "" >> "$niri_config"
            echo "$include_line" >> "$niri_config"
        fi
        success "Niri config integrated safely ($niri_config)."
    done

    # 2. Hyprland integration (if Hyprland is installed or hyprland.conf exists)
    local hypr_conf="$xdg_cfg/hypr/hyprland.conf"
    if [[ -f "$hypr_conf" ]]; then
        if ! grep -qE 'agility-shell' "$hypr_conf"; then
            info "Appending Agility Shell startup guard to Hyprland config ($hypr_conf)..."
            {
                echo ""
                echo "# Agility Shell"
                echo "exec-once = systemctl --user is-active --quiet agility-shell.service || agility-shell"
            } >> "$hypr_conf"
        fi
        success "Hyprland config integrated safely ($hypr_conf)."
    fi
}

setup_matugen() {
    local template_src="$SYSTEM_DATA/style/agility-shell-colors.css"
    if [[ ! -f "$template_src" ]]; then
        # Native Rust daemon invokes `matugen -j hex` directly; no external template needed.
        return 0
    fi

    info "Configuring Matugen templates..."
    local matugen_config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/matugen"
    local matugen_conf="$matugen_config_dir/config.toml"

    mkdir -p "$matugen_config_dir"
    [[ ! -f "$matugen_conf" ]] && touch "$matugen_conf"

    if ! grep -q "^\[config\]$" "$matugen_conf"; then
        printf "[config]\n" >> "$matugen_conf"
    fi

    if ! grep -q "\[templates.agility\]" "$matugen_conf"; then
        cat <<MATUGEN_EOF >> "$matugen_conf"

# Agility Shell Colors
[templates.agility]
input_path = '$template_src'
output_path = '$USER_CONFIG/custom_style/colors.css'
MATUGEN_EOF
    fi
    success "Matugen configured."
}

setup_battery_limit_sudoers() {
    local has_battery=false
    local bat_dir
    for bat_dir in /sys/class/power_supply/BAT* /sys/class/power_supply/macsmc-battery; do
        if [[ -e "$bat_dir" ]]; then
            has_battery=true
            break
        fi
    done

    if [[ "$has_battery" != "true" ]]; then
        return 0
    fi

    info "Configuring passwordless sudo rule for battery charge limiter..."
    local target_user
    target_user="$(id -un)"
    local xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
    local sudoers_file="/etc/sudoers.d/agility-battery"
    local tmp_sudoers
    tmp_sudoers="$(mktemp)"

    printf '%s ALL=(ALL) NOPASSWD: %s/quickshell/agility/Scripts/system/toggle_battery_limit.sh, %s/scripts/toggle_battery_limit.sh, %s/quickshell/Scripts/system/toggle_battery_limit.sh\n' \
        "$target_user" "$SYSTEM_DATA" "$SYSTEM_DATA" "$xdg_cfg" > "$tmp_sudoers"

    if command -v visudo &>/dev/null; then
        if ! visudo -cf "$tmp_sudoers" >/dev/null 2>&1; then
            rm -f "$tmp_sudoers"
            warn "Generated sudoers rule failed visudo validation; skipping $sudoers_file."
            return 0
        fi
    fi

    run_priv install -m 0440 "$tmp_sudoers" "$sudoers_file" || true
    rm -f "$tmp_sudoers"
    success "Battery charge limit sudoers rule configured."
}

setup_systemd_service() {
    if ! command -v systemctl &>/dev/null; then
        info "systemd not detected; start Agility Shell via 'agl start' or your compositor autostart."
        return 0
    fi

    if ! has_systemd_user; then
        warn "systemd user session is not active right now (e.g. TTY/chroot/non-systemd init)."
        info "You can enable the service once inside your graphical session: systemctl --user enable agility-shell.service"
        return 0
    fi

    info "Reloading systemd user daemon..."
    systemctl --user daemon-reload || true
    prompt_user "  Would you like to enable the Agility Shell systemd user service on login? [Y/n]: " enable_choice "y"
    case "$enable_choice" in
        [nN]|[nN][oO])
            info "Systemd service enable skipped. You can enable anytime via: systemctl --user enable agility-shell.service"
            ;;
        *)
            systemctl --user enable agility-shell.service || true
            success "Agility Shell systemd user service enabled."
            ;;
    esac
}

# -- Check if Agility Shell is already installed -------------------------------
is_agility_installed() {
    if [[ -f "/usr/bin/agl" || -f "/usr/bin/agilityd" || -f "/usr/bin/agility-shell" || -d "$SYSTEM_DATA" ]]; then
        return 0
    fi
    if [[ -d "$USER_CONFIG" && (-f "$USER_CONFIG/config/config.json" || -f "$USER_CONFIG/main.py" || -f "$USER_CONFIG/bar.py") ]]; then
        return 0
    fi
    if pacman -Qq agility-shell agility-shell-git &>/dev/null; then
        return 0
    fi
    return 1
}

# -- Prepare Source Directory (Preserving Local Developer Checkouts) -----------
prepare_install_workdir() {
    local from_source="$1"
    local requested_tag="$2"
    local work_dir=""
    local cleanup=false
    local resolved_tag="$requested_tag"

    if [[ "$IS_LOCAL_REPO" == "true" ]]; then
        if [[ "$(realpath "$LOCAL_SRC_DIR" 2>/dev/null)" == "$(realpath "$USER_CONFIG" 2>/dev/null)"* ]]; then
            work_dir="$(mktemp -d)"
            cleanup=true
            info "Staging installer sources from $LOCAL_SRC_DIR..."
            cp -r "$LOCAL_SRC_DIR"/. "$work_dir/"
        else
            work_dir="$LOCAL_SRC_DIR"
        fi
        if [[ -z "$resolved_tag" || "$resolved_tag" == "latest" ]] && [[ -d "$work_dir/.git" ]]; then
            local git_tag
            git_tag="$(git -C "$work_dir" tag -l --sort=-v:refname | grep -E '^v?[0-9]+(\.[0-9]+)+' | head -n 1 || true)"
            [[ -n "$git_tag" ]] && resolved_tag="$git_tag"
        fi
    else
        work_dir="$(mktemp -d)"
        cleanup=true
        info "Cloning Agility Shell from $REPO_URL..."
        git clone "$REPO_URL" "$work_dir/repo"
        work_dir="$work_dir/repo"

        cd "$work_dir"
        git fetch --prune --tags origin

        if [[ -n "$resolved_tag" && "$resolved_tag" != "latest" ]]; then
            info "Checking out requested tag: $resolved_tag..."
            git checkout -f "$resolved_tag" 2>/dev/null || git checkout -f "tags/$resolved_tag" 2>/dev/null || true
        elif [[ "$from_source" == "false" ]]; then
            local latest_tag
            latest_tag="$(git tag -l --sort=-v:refname | grep -E '^v?[0-9]+(\.[0-9]+)+' | head -n 1 || true)"
            if [[ -n "$latest_tag" ]]; then
                info "Using latest release tag $latest_tag..."
                git checkout -f "$latest_tag" 2>/dev/null || git checkout -f "tags/$latest_tag" 2>/dev/null || true
                resolved_tag="$latest_tag"
            else
                resolved_tag="latest"
            fi
        else
            info "Using latest development source from main..."
            git checkout -f main 2>/dev/null || git checkout -b main origin/main
            git reset --hard origin/main
            resolved_tag="latest"
        fi
    fi

    printf '%s\n%s\n%s\n' "$work_dir" "$cleanup" "$resolved_tag"
}

# -- Update Shell and Cure Configurations --------------------------------------
do_update_and_cure() {
    local tag="${1:-}"
    local from_source="${2:-false}"
    local method="${3:-make}"
    info "Starting update and configuration cure for Agility Shell..."

    detect_priv_cmd

    local work_info
    work_info="$(prepare_install_workdir "$from_source" "$tag")"
    local work_dir cleanup_work_dir selected_tag
    work_dir="$(printf '%s\n' "$work_info" | sed -n '1p')"
    cleanup_work_dir="$(printf '%s\n' "$work_info" | sed -n '2p')"
    selected_tag="$(printf '%s\n' "$work_info" | sed -n '3p')"

    scan_and_remove_old_shell
    install_system_files "$work_dir" "$method" "$from_source" "$selected_tag"

    seed_user_configuration "$work_dir"
    integrate_compositor
    setup_matugen
    setup_battery_limit_sudoers
    setup_systemd_service

    if [[ "$cleanup_work_dir" == "true" ]]; then
        rm -rf "$work_dir"
    fi

    # Check only for missing dependencies after updating the shell
    check_and_install_deps false

    echo
    success "Agility Shell successfully updated and configuration cured!"
    echo
    echo -e "  ${BOLD}Restart shell to apply changes:${RESET}"
    echo -e "    ${CYAN}agl restart${RESET}   (or systemctl --user restart agility-shell)"
    echo
}

# -- Install Shell (Fresh / Core) ----------------------------------------------
do_install() {
    local method="${1:-make}"
    local from_source="${2:-false}"
    local tag="${3:-}"
    info "Starting installation of Agility Shell (Prebuilt: $([[ "$from_source" == "true" ]] && echo "no (from source)" || echo "yes"))..."

    detect_priv_cmd
    check_and_install_deps false

    local work_info
    work_info="$(prepare_install_workdir "$from_source" "$tag")"
    local work_dir cleanup_work_dir selected_tag
    work_dir="$(printf '%s\n' "$work_info" | sed -n '1p')"
    cleanup_work_dir="$(printf '%s\n' "$work_info" | sed -n '2p')"
    selected_tag="$(printf '%s\n' "$work_info" | sed -n '3p')"

    scan_and_remove_old_shell
    install_system_files "$work_dir" "$method" "$from_source" "$selected_tag"
    seed_user_configuration "$work_dir"
    integrate_compositor
    setup_matugen
    setup_battery_limit_sudoers
    setup_systemd_service

    if [[ "$cleanup_work_dir" == "true" ]]; then
        rm -rf "$work_dir"
    fi

    echo
    success "Agility Shell installed successfully!"
    echo
    echo -e "  ${BOLD}Start shell:${RESET}"
    echo -e "    ${CYAN}agl start${RESET}       (or systemctl --user start agility-shell)"
    echo
    echo -e "  ${BOLD}CLI Commands:${RESET}"
    echo -e "    ${CYAN}agl restart${RESET}     - Restart running shell"
    echo -e "    ${CYAN}agl status${RESET}      - Inspect shell runtime status and logs"
    echo -e "    ${CYAN}agl update${RESET}      - Update Agility Shell in place"
    echo -e "    ${CYAN}agl uninstall${RESET}   - Cleanly remove"
    echo
    echo -e "  ${BOLD}User Configuration:${RESET}"
    echo -e "    ${CYAN}$USER_CONFIG/config/config.json${RESET}"
    echo
}

show_help() {
    cat << EOF
Agility Shell Installer

USAGE:
    install.sh [OPTIONS]

OPTIONS:
    --update, --cure            Update shell and cure existing configurations
    --fresh                     Open fresh installation menu
    --prebuilt                  Install prebuilt release binaries (Default)
    --from-source, --build, -b  Compile Rust workspace from source using cargo
    --pacman, -p                Install using native Arch pacman package (makepkg -si)
    --make, -m                  Install using Makefile directly (/usr/bin & /usr/share)
    --version, --tag <TAG>      Specify release tag to install (default: latest)
    --deps, --check-deps, -d    Audit and install/update specific dependencies safely
    -y, --yes                   Non-interactive mode (accept defaults)
    --help, -h                  Show this help message

ONELINER:
    curl -fsSL https://raw.githubusercontent.com/TattvaOrg/agility-shell/main/install.sh | bash
EOF
}

fresh_install_menu() {
    local tag="${1:-}"
    local method="${2:-make}"
    echo
    echo -e "  ${BOLD}Select installation method:${RESET}"
    echo -e "  ${BOLD}1)${RESET} ${CYAN}Latest Release${RESET} (Prebuilt binary) ${GREEN}(Recommended)${RESET}"
    echo -e "     ${DIM}Directly downloads and installs official release binaries.${RESET}"
    echo -e "  ${BOLD}2)${RESET} ${YELLOW}Compile by yourself${RESET} (Build from source)"
    echo -e "     ${DIM}Compiles the Rust workspace locally using cargo.${RESET}"
    echo -e "  ${BOLD}3)${RESET} Cancel"
    echo
    prompt_user "  Enter choice [1/2/3] (default: 1): " inst_choice "1"
    case "$inst_choice" in
        1|[bB][iI][nN]*|[pP][rR][eE]*)
            do_install "$method" false "$tag"
            ;;
        2|[sS][oO][uU][rR][cC][eE]*|[bB][uU][iI][lL][dD]*)
            do_install "$method" true "$tag"
            ;;
        3|[cC]|[qQ]|[eE][xX][iI][tT])
            info "Installation cancelled."
            exit 0
            ;;
        *)
            die "Invalid choice: '$inst_choice'"
            ;;
    esac
}

main_menu_choice() {
    if is_agility_installed; then
        echo -e "  ${BOLD}Existing Agility Shell installation detected.${RESET}"
        echo
        echo -e "  Please choose an option:"
        echo -e "  ${BOLD}1)${RESET} ${CYAN}Update Shell & Cure Configs${RESET} ${GREEN}(Recommended)${RESET}"
        echo -e "     ${DIM}Safely cures and migrates configs, cleans legacy files, and updates shell.${RESET}"
        echo -e "  ${BOLD}2)${RESET} ${GREEN}Fresh Install${RESET}"
        echo -e "     ${DIM}Perform a fresh install (latest release binary or compile by yourself).${RESET}"
        echo -e "  ${BOLD}3)${RESET} ${BLUE}Test & Install Dependencies Step-by-Step${RESET}"
        echo -e "  ${BOLD}4)${RESET} Cancel"
        echo
        prompt_user "  Enter choice [1/2/3/4] (default: 1): " choice "1"
        case "$choice" in
            1|[uU]|[uU][pP]*)
                do_update_and_cure "" false "make"
                ;;
            2|[fF]|[fF][rR]*)
                fresh_install_menu "" "make"
                ;;
            3|[dD]*)
                test_and_install_deps_step_by_step true
                ;;
            4|[qQ]|[eE][xX][iI][tT])
                info "Installation cancelled."
                exit 0
                ;;
            *)
                die "Invalid choice: '$choice'"
                ;;
        esac
    else
        echo -e "  No previous Agility Shell installation found."
        fresh_install_menu "" "make"
    fi
}

main() {
    check_arch
    check_not_root

    local method="make"
    local from_source=false
    local tag=""
    local check_deps_only=false
    local do_update=false
    local interactive=true

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --deps|--check-deps|-d|deps)
                check_deps_only=true
                interactive=false
                shift
                ;;
            --update|--cure|update|cure)
                do_update=true
                interactive=false
                shift
                ;;
            --fresh|fresh)
                interactive=true
                shift
                ;;
            --pacman|-p|pacman)
                method="pacman"
                interactive=false
                shift
                ;;
            --make|-m|make)
                method="make"
                interactive=false
                shift
                ;;
            --from-source|--source|--build|-b|build)
                from_source=true
                interactive=false
                shift
                ;;
            --prebuilt)
                from_source=false
                interactive=false
                shift
                ;;
            --version|--tag|-v)
                tag="${2:-}"
                interactive=false
                shift 2 || shift
                ;;
            -y|--yes)
                AGL_NONINTERACTIVE=true
                export AGL_NONINTERACTIVE
                shift
                ;;
            --help|-h|help)
                show_help
                exit 0
                ;;
            *)
                error "Unknown option: '$1'"
                show_help
                exit 1
                ;;
        esac
    done

    if [[ "$check_deps_only" == "true" ]]; then
        test_and_install_deps_step_by_step true
        exit 0
    fi

    if [[ "$do_update" == "true" ]]; then
        do_update_and_cure "$tag" "$from_source" "$method"
        exit 0
    fi

    if [[ "$interactive" == "true" ]]; then
        echo
        echo -e "${BOLD}${CYAN}+==================================+${RESET}"
        echo -e "${BOLD}${CYAN}|       Agility Shell Setup        |${RESET}"
        echo -e "${BOLD}${CYAN}+==================================+${RESET}"
        echo
        main_menu_choice
    else
        do_install "$method" "$from_source" "$tag"
    fi
}

main "$@"
