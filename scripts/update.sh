#!/usr/bin/env bash
# =============================================================================
#  Agility Shell -- Updater
#  Updates system-wide Agility Shell installation while preserving user configs.
# =============================================================================

set -euo pipefail

SCRIPT_SRC="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [[ -n "$SCRIPT_SRC" && "$SCRIPT_SRC" != "bash" && "$SCRIPT_SRC" != "sh" && "$SCRIPT_SRC" != "/dev/stdin" && -f "$SCRIPT_SRC" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_SRC")" 2>/dev/null && pwd || echo "")"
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

audit_and_update_dependencies() {
    local include_outdated="${1:-false}"
    if [[ "$include_outdated" == "true" ]]; then
        info "Auditing runtime dependencies (checking missing and outdated packages)..."
        load_outdated_cache
    else
        info "Checking for missing runtime dependencies..."
    fi

    local missing_pacman=()
    local outdated_pacman=()
    local missing_aur=()
    local outdated_aur=()
    local pkg

    mapfile -t runtime_deps < <(resolve_runtime_pacman_deps)

    for pkg in "${runtime_deps[@]}"; do
        if ! is_pkg_installed "$pkg"; then
            missing_pacman+=("$pkg")
        elif [[ "$include_outdated" == "true" ]] && is_pkg_outdated "$pkg"; then
            outdated_pacman+=("$pkg")
        fi
    done

    for pkg in ${AUR_DEPS[@]+"${AUR_DEPS[@]}"}; do
        if ! is_pkg_installed "$pkg"; then
            missing_aur+=("$pkg")
        elif [[ "$include_outdated" == "true" ]] && is_pkg_outdated "$pkg"; then
            outdated_aur+=("$pkg")
        fi
    done

    if [[ ${#missing_pacman[@]} -eq 0 && ${#outdated_pacman[@]} -eq 0 && ${#missing_aur[@]} -eq 0 && ${#outdated_aur[@]} -eq 0 ]]; then
        if [[ "$include_outdated" == "true" ]]; then
            success "All runtime dependencies are up to date."
        else
            success "All required runtime dependencies are installed."
        fi
        return 0
    fi

    if [[ ${#missing_pacman[@]} -gt 0 ]]; then
        echo
        warn "Missing pacman packages: ${missing_pacman[*]}"
        prompt_user "  Install missing dependencies now? [Y/n]: " miss_choice "y"
        case "$miss_choice" in
            [nN]|[nN][oO])
                warn "Skipped installing missing packages (${missing_pacman[*]})."
                ;;
            *)
                pacman_install_targeted "missing" "${missing_pacman[@]}" || die "Required dependencies could not be installed. Run 'sudo pacman -Syu' and re-run this script."
                success "Missing dependencies installed."
                ;;
        esac
    fi

    if [[ "$include_outdated" == "true" && ${#outdated_pacman[@]} -gt 0 ]]; then
        echo
        warn "Outdated pacman packages: ${outdated_pacman[*]}"
        prompt_user "  Try updating these specific packages now? [y/N]: " dep_choice "n"
        case "$dep_choice" in
            [yY]|[yY][eE][sS])
                pacman_install_targeted "upgrade" "${outdated_pacman[@]}" || warn "Continuing with existing installed dependency versions."
                ;;
            *)
                info "Keeping existing installed packages."
                ;;
        esac
    fi

    local aur_helper
    aur_helper="$(get_aur_helper)"
    local aur_targets=("${missing_aur[@]}")
    [[ "$include_outdated" == "true" ]] && aur_targets+=("${outdated_aur[@]}")
    if [[ ${#aur_targets[@]} -gt 0 && -n "$aur_helper" ]]; then
        info "Updating AUR dependencies via $aur_helper (${aur_targets[*]})..."
        "$aur_helper" -S --needed "${aur_targets[@]}" || warn "AUR dependency update had errors."
    fi
}

do_update() {
    local target_channel=""
    local build_mode="auto" # auto | prebuilt | source
    local custom_tag=""
    local use_local=false
    local skip_deps=false
    local check_outdated_deps=false

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --main|-m|main)
                target_channel="main"
                shift
                ;;
            --release|-r|--stable|release|stable)
                target_channel="release"
                shift
                ;;
            --from-source|--source|--build|-b|build)
                build_mode="source"
                shift
                ;;
            --prebuilt)
                build_mode="prebuilt"
                shift
                ;;
            --local|-l|local)
                use_local=true
                shift
                ;;
            --deps|-d)
                check_outdated_deps=true
                shift
                ;;
            --skip-deps)
                skip_deps=true
                shift
                ;;
            --version|--tag|-v)
                custom_tag="${2:-}"
                target_channel="release"
                shift 2 || shift
                ;;
            -y|--yes)
                AGL_NONINTERACTIVE=true
                export AGL_NONINTERACTIVE
                shift
                ;;
            --help|-h)
                echo -e "${BOLD}Usage:${RESET} update.sh [options]"
                echo -e "  ${CYAN}--release, -r${RESET}          Update to latest stable release tag (uses prebuilt binaries by default)"
                echo -e "  ${CYAN}--main, -m${RESET}             Update to main branch (compiles from source by default)"
                echo -e "  ${CYAN}--local, -l${RESET}            Install/update directly from the current local checkout without resetting git"
                echo -e "  ${CYAN}--prebuilt${RESET}             Prefer prebuilt GitHub release binaries"
                echo -e "  ${CYAN}--from-source, --build${RESET} Compile Rust workspace from source using cargo"
                echo -e "  ${CYAN}--version, -v <TAG>${RESET}    Update to specific release tag"
                echo -e "  ${CYAN}--deps, -d${RESET}             Also check & try updating outdated runtime dependencies"
                echo -e "  ${CYAN}--skip-deps${RESET}            Skip checking for missing dependencies"
                echo -e "  ${CYAN}-y, --yes${RESET}              Non-interactive mode (accept defaults)"
                echo -e "  ${CYAN}--help, -h${RESET}             Show this help message"
                exit 0
                ;;
            *)
                error "Unknown option: '$1'"
                exit 1
                ;;
        esac
    done

    detect_priv_cmd

    info "Locating Agility Shell repository..."
    local repo_dir=""
    local is_in_tree=false
    if [[ -n "$SCRIPT_DIR" && -d "$SCRIPT_DIR/../.git" ]]; then
        repo_dir="$(cd "$SCRIPT_DIR/.." && pwd)"
        is_in_tree=true
        info "Using in-tree repository at $repo_dir"
    else
        local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/agility-shell"
        repo_dir="$cache_dir/repo"
        if [[ -d "$repo_dir/.git" ]]; then
            info "Reusing persistent repository cache at $repo_dir"
        else
            info "Initializing repository cache at $repo_dir..."
            mkdir -p "$cache_dir"
            git clone "$REPO_URL" "$repo_dir"
        fi
    fi

    cd "$repo_dir"

    local has_local_changes=false
    if [[ "$is_in_tree" == "true" ]]; then
        if [[ -n "$(git status --porcelain 2>/dev/null)" ]]; then
            has_local_changes=true
        else
            local ahead_count
            ahead_count="$(git rev-list --count origin/main..HEAD 2>/dev/null || echo 0)"
            if [[ "$ahead_count" -gt 0 ]]; then
                has_local_changes=true
            fi
        fi
    fi

    if [[ "$use_local" == "true" || "$has_local_changes" == "true" ]]; then
        info "Preserving local working tree/commits in $repo_dir (skipping remote git reset)."
        target_channel="${target_channel:-main}"
        if [[ "$build_mode" == "auto" ]]; then
            build_mode="source"
        fi
        local local_desc
        local_desc="$(git describe --tags --always --dirty 2>/dev/null || git rev-parse --short HEAD)"
        success "Using local repository state: $local_desc"
    else
        info "Fetching delta changes and release tags from remote..."
        git remote set-url origin "$REPO_URL" 2>/dev/null || true
        git fetch --prune --tags origin

        local latest_tag
        latest_tag="$(git tag -l --sort=-v:refname | grep -E '^v?[0-9]+(\.[0-9]+)+' | head -n 1 || true)"
        if [[ -z "$latest_tag" ]]; then
            latest_tag="$(git tag -l --sort=-v:refname | head -n 1 || true)"
        fi
        latest_tag="${latest_tag:-1.2.2}"

        local current_desc main_hash display_tag
        current_desc="$(git describe --tags --always 2>/dev/null || echo "unknown")"
        main_hash="$(git rev-parse --short origin/main 2>/dev/null || echo "head")"
        display_tag="$latest_tag"
        [[ "$display_tag" =~ ^[0-9] ]] && display_tag="v$display_tag"

        echo ""
        echo -e "  ${BOLD}Current local version:${RESET} ${CYAN}$current_desc${RESET}"
        echo -e "  ${BOLD}Latest release tag:${RESET}   ${GREEN}$display_tag${RESET}"
        echo -e "  ${BOLD}Main branch head:${RESET}     ${CYAN}$main_hash${RESET}"
        echo ""

        if [[ -z "$target_channel" ]]; then
            echo -e "${BOLD}Select update channel:${RESET}"
            echo -e "  ${GREEN}[1]${RESET} Latest Release (${GREEN}$display_tag${RESET}) - ${DIM:-}Tested, stable prebuilt binaries${RESET}"
            echo -e "  ${CYAN}[2]${RESET} Main branch (${CYAN}latest development${RESET}) - ${DIM:-}Newest features & fixes (built from source)${RESET}"
            echo ""
            prompt_user "  Enter choice [1/2] (default: 1): " channel_choice "1"
            case "$channel_choice" in
                2|[mM]|[mM][aA][iI][nN])
                    target_channel="main"
                    ;;
                *)
                    target_channel="release"
                    ;;
            esac
        fi

        local target_ref=""
        if [[ "$target_channel" == "main" ]]; then
            target_ref="origin/main"
            info "Switching to main (latest development)..."
            git checkout -f main 2>/dev/null || git checkout -b main origin/main
            git reset --hard origin/main
        else
            target_ref="${custom_tag:-$latest_tag}"
            info "Switching to Release $target_ref..."
            git checkout -f "$target_ref" 2>/dev/null || git checkout -f "tags/$target_ref"
        fi

        local updated_desc
        updated_desc="$(git describe --tags --always 2>/dev/null || git rev-parse --short HEAD)"
        success "Repository switched to: $updated_desc"
    fi

    # Resolve build mode: main builds from source by default so binaries match QML;
    # release uses prebuilt release binaries by default.
    local from_source=false
    if [[ "$build_mode" == "source" ]]; then
        from_source=true
    elif [[ "$build_mode" == "auto" && "$target_channel" == "main" ]]; then
        from_source=true
    fi

    local is_pacman=false
    if pacman -Q agility-shell-git &>/dev/null || pacman -Q agility-shell &>/dev/null; then
        is_pacman=true
    fi

    local used_prebuilt=false
    if [[ "$from_source" == "false" ]]; then
        local dl_tag="${custom_tag:-}"
        if [[ -z "$dl_tag" ]]; then
            if [[ "$target_channel" == "main" ]]; then
                dl_tag="latest"
            else
                dl_tag="$(git describe --tags --exact-match 2>/dev/null || echo "latest")"
            fi
        fi

        if download_and_extract_prebuilt "$repo_dir" "$dl_tag" "false"; then
            used_prebuilt=true
        else
            warn "Prebuilt binaries not found for this update; compiling from source instead."
            check_and_install_source_deps
        fi
    else
        check_and_install_source_deps
    fi

    if [[ "$is_pacman" == "true" ]]; then
        info "Updating native Arch pacman package via makepkg..."
        if [[ "$used_prebuilt" == "false" ]]; then
            make build
        fi
        makepkg -sf --noconfirm
        local pkg_file
        pkg_file="$(ls -t agility-shell-git-*.pkg.tar.* 2>/dev/null | head -n 1 || true)"
        if [[ -n "$pkg_file" && -f "$pkg_file" ]]; then
            run_priv pacman -U --needed --noconfirm --overwrite "*" "$pkg_file"
            success "Pacman package updated successfully."
        else
            warn "Built package file not found; falling back to direct system installation..."
            if [[ "$used_prebuilt" == "false" ]]; then
                make build
            fi
            run_priv make PREFIX="/usr" PREBUILT_DIR=target/release install-prebuilt
        fi
    else
        if [[ "$used_prebuilt" == "true" ]]; then
            info "Installing prebuilt release binaries and system files via Makefile..."
            run_priv make PREFIX="/usr" PREBUILT_DIR=target/release install-prebuilt
            success "System files and prebuilt binaries updated in /usr/bin and /usr/share."
        else
            info "Compiling Next-Gen Rust workspace..."
            make build
            info "Updating system files and Next-Gen binaries via Makefile..."
            run_priv make PREFIX="/usr" PREBUILT_DIR=target/release install-prebuilt
        fi
    fi

    seed_user_configuration "$repo_dir"

    if [[ "$skip_deps" == "false" ]]; then
        audit_and_update_dependencies "$check_outdated_deps"
    else
        info "Dependency check skipped (--skip-deps)."
    fi

    if has_systemd_user; then
        systemctl --user daemon-reload || true
    fi

    echo
    success "Agility Shell successfully updated!"
    echo
    prompt_user "  Would you like to restart Agility Shell now? [Y/n]: " restart_choice "y"
    case "$restart_choice" in
        [nN]|[nN][oO])
            info "Restart skipped. Run 'agl restart' whenever you are ready."
            ;;
        *)
            if command -v agl &>/dev/null; then
                exec agl restart
            elif has_systemd_user; then
                systemctl --user restart agility-shell || true
            fi
            ;;
    esac

    exit 0
}

show_banner "Updater"
check_arch
check_not_root
do_update "$@"
