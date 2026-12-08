#!/usr/bin/env bash
# =============================================================================
#  Agility Shell -- Root Start Wrapper (Forwarder)
#  Next-Gen Rust & Quickshell Architecture
# =============================================================================

SCRIPT_SRC="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [[ -n "$SCRIPT_SRC" && "$SCRIPT_SRC" != "bash" && "$SCRIPT_SRC" != "sh" && "$SCRIPT_SRC" != "/dev/stdin" && -f "$SCRIPT_SRC" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_SRC")" 2>/dev/null && pwd || echo "")"
fi
XDG_CFG="${XDG_CONFIG_HOME:-$HOME/.config}"

if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/scripts/start.sh" ]]; then
    exec "$SCRIPT_DIR/scripts/start.sh" "$@"
elif command -v agl >/dev/null 2>&1; then
    exec agl start "$@"
elif command -v agility-shell >/dev/null 2>&1; then
    exec agility-shell "$@"
elif [[ -f "$XDG_CFG/agility-shell/scripts/start.sh" ]]; then
    exec "$XDG_CFG/agility-shell/scripts/start.sh" "$@"
else
    echo "Error: Agility Shell launcher not found." >&2
    exit 1
fi
