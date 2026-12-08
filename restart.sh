#!/usr/bin/env bash
# =============================================================================
#  Agility Shell -- Root Restart Wrapper (Forwarder)
#  Next-Gen Rust & Quickshell Architecture
# =============================================================================

SCRIPT_SRC="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [[ -n "$SCRIPT_SRC" && "$SCRIPT_SRC" != "bash" && "$SCRIPT_SRC" != "sh" && "$SCRIPT_SRC" != "/dev/stdin" && -f "$SCRIPT_SRC" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_SRC")" 2>/dev/null && pwd || echo "")"
fi
XDG_CFG="${XDG_CONFIG_HOME:-$HOME/.config}"

if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/scripts/restart.sh" ]]; then
    exec "$SCRIPT_DIR/scripts/restart.sh" "$@"
elif command -v agl >/dev/null 2>&1; then
    exec agl restart "$@"
elif [[ -f "$XDG_CFG/agility-shell/scripts/restart.sh" ]]; then
    exec "$XDG_CFG/agility-shell/scripts/restart.sh" "$@"
else
    echo "Restart script not found!" >&2
    exit 1
fi
