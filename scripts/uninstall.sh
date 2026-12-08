#!/usr/bin/env bash
# =============================================================================
#  Agility Shell -- Uninstaller
#  Cleanly terminates running processes and totally removes Agility Shell.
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

XDG_CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
NIRI_CONFIG="$XDG_CFG/niri/config.kdl"
LNIRI_CONFIG="$XDG_CFG/Lniri/config.kdl"
HYPR_CONFIG="$XDG_CFG/hypr/hyprland.conf"
MATUGEN_CONFIG="$XDG_CFG/matugen/config.toml"
SUDOERS_FILE="/etc/sudoers.d/agility-battery"

PURGE=false
FORCE=false

for arg in "$@"; do
    case "$arg" in
        --purge)
            PURGE=true
            ;;
        -y|--yes)
            FORCE=true
            AGL_NONINTERACTIVE=true
            export AGL_NONINTERACTIVE
            ;;
        -h|--help)
            echo "Usage: uninstall.sh [options]"
            echo ""
            echo "Options:"
            echo "  --purge        Completely remove user configurations, styles, and cached states"
            echo "  -y, --yes      Do not prompt for confirmation"
            echo "  -h, --help     Show this help message"
            exit 0
            ;;
    esac
done

show_banner "Uninstaller"
echo -e "  ${YELLOW}${BOLD}This will completely remove Agility Shell from your system.${RESET}"
echo ""

if [[ "$FORCE" == "false" ]]; then
    prompt_user "  Are you sure you want to completely uninstall Agility Shell? [y/N]: " confirm "n"
    case "$confirm" in
        [yY]|[yY][eE][sS]) ;;
        *)
            info "Uninstallation cancelled."
            exit 0
            ;;
    esac
fi

# 1. Stopping running processes and services
info "Stopping running processes and services..."
if has_systemd_user; then
    systemctl --user stop agility-shell.service 2>/dev/null || true
    systemctl --user disable agility-shell.service 2>/dev/null || true
    systemctl --user reset-failed agility-shell.service 2>/dev/null || true
fi

# Terminate running Agility Shell instances
pkill -TERM -x agilityd 2>/dev/null || true
pkill -TERM -x agl 2>/dev/null || true
pkill -TERM -x agility-shell 2>/dev/null || true
pkill -TERM -f "quickshell.*agility" 2>/dev/null || true
sleep 0.5 2>/dev/null || true
pkill -KILL -x agilityd 2>/dev/null || true
pkill -KILL -x agl 2>/dev/null || true
pkill -KILL -x agility-shell 2>/dev/null || true
pkill -KILL -f "quickshell.*agility" 2>/dev/null || true
success "All running processes and services stopped."

detect_priv_cmd

# 2. Removing native pacman package if tracked
if command -v pacman &>/dev/null && (pacman -Qq agility-shell-git &>/dev/null || pacman -Qq agility-shell &>/dev/null); then
    info "Removing native pacman package..."
    run_priv pacman -R --noconfirm agility-shell-git 2>/dev/null || run_priv pacman -R --noconfirm agility-shell 2>/dev/null || true
    success "Native pacman package removed."
fi

# 3. Removing system-installed binaries and files
info "Removing system-installed files and binaries..."
run_priv rm -f /usr/bin/agility-shell /usr/bin/agilityd /usr/bin/agl \
           /usr/local/bin/agility-shell /usr/local/bin/agilityd /usr/local/bin/agl \
           /usr/lib/systemd/user/agility-shell.service \
           /usr/share/applications/agility-shell.desktop \
           /usr/share/applications/minflair-*.desktop \
           /etc/systemd/user/agility-shell.service \
           "$SUDOERS_FILE" 2>/dev/null || true
run_priv rm -rf "$SYSTEM_DATA" "$SYSTEM_LIB" 2>/dev/null || true

# User-level binary, service, and desktop links cleanup
rm -f "$HOME/.local/bin/agl" "$HOME/.local/bin/agilityd" "$HOME/.local/bin/agility-shell" \
      "$XDG_DATA/applications/agility-shell.desktop" \
      "$XDG_DATA/applications/minflair-"*.desktop \
      "$XDG_CFG/systemd/user/agility-shell.service" \
      "$XDG_CFG/systemd/user/default.target.wants/agility-shell.service" \
      "$XDG_CFG/systemd/user/graphical-session.target.wants/agility-shell.service" 2>/dev/null || true

if has_systemd_user; then
    systemctl --user daemon-reload || true
fi
success "System files, binaries, systemd units, and sudoers rules removed."

# 4. Cleaning compositor configurations
info "Cleaning compositor configurations..."
for niri_cfg in "$NIRI_CONFIG" "$LNIRI_CONFIG"; do
    if [[ -f "$niri_cfg" ]]; then
        info "Cleaning Niri configuration ($niri_cfg)..."
        sed -i '/agility-shell/d' "$niri_cfg" 2>/dev/null || true
        sed -i '/caffyne-shell/d' "$niri_cfg" 2>/dev/null || true
        sed -i '/spawn-at-startup.*agility/d' "$niri_cfg" 2>/dev/null || true
        success "Niri config cleaned ($niri_cfg)."
    fi
done

if [[ -f "$HYPR_CONFIG" ]]; then
    info "Cleaning Hyprland configuration ($HYPR_CONFIG)..."
    sed -i '/agility-shell/d' "$HYPR_CONFIG" 2>/dev/null || true
    sed -i '/agilityd/d' "$HYPR_CONFIG" 2>/dev/null || true
    success "Hyprland config cleaned."
fi

# 5. Cleaning Matugen templates
if [[ -f "$MATUGEN_CONFIG" ]]; then
    info "Cleaning Matugen template configurations ($MATUGEN_CONFIG)..."
    sed -i '/# Agility Shell Colors/d' "$MATUGEN_CONFIG" 2>/dev/null || true
    # Remove [templates.agility] block up to next section
    sed -i '/\[templates\.agility\]/,/^[[:space:]]*\[/{/^[[:space:]]*\[templates\.agility\]/d; /^[[:space:]]*\[/!d}' "$MATUGEN_CONFIG" 2>/dev/null || true
    success "Matugen config cleaned."
fi

# 6. Cleaning cache and user configuration
rm -rf "$USER_CACHE"

if [[ "$PURGE" == "false" && "$FORCE" == "false" ]]; then
    echo ""
    echo -e "  ${BOLD}User Configuration Handling:${RESET}"
    echo -e "  ${GREEN}[1]${RESET} Keep user configurations & custom styles in $USER_CONFIG (Default)"
    echo -e "  ${RED}[2]${RESET} Purge everything (delete $USER_CONFIG, runtime states & backups)"
    echo ""
    prompt_user "  Enter choice [1/2] (default: 1): " purge_choice "1"
    case "$purge_choice" in
        2|[pP]|[yY]*)
            PURGE=true
            ;;
        *)
            PURGE=false
            ;;
    esac
fi

if [[ "$PURGE" == "true" ]]; then
    info "Purging all user configurations, states, and backups..."
    rm -rf "$USER_CONFIG" "$USER_STATE" 2>/dev/null || true
    rm -rf "$XDG_CFG/agility-shell.backup-"* 2>/dev/null || true
    success "All user configurations, styles, states, and backups purged."
else
    info "Preserved user configurations in $USER_CONFIG"
    info "(To delete them, pass --purge or remove manually: rm -rf $USER_CONFIG)"
fi

echo ""
success "Agility Shell has been completely removed from your system."
