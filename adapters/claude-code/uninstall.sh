#!/usr/bin/env bash
# dinomem-neuron Claude Code adapter — first-class native adapter.
# Thin wrapper: shared logic in adapters/_common.sh (idempotent, marker-bounded
# instruction block with backup, config backup on change, MEMORY.md untouched,
# no cron jobs created). See adapters/claude-code/README.md.
set -euo pipefail
HARNESS="claude-code"; DISPLAY="Claude Code"
HOME_FLAG="--claude-home"; HOME_DEFAULT="${CLAUDE_HOME:-$HOME/.claude}"
SKILLS_TEMPLATE="{target}/.claude/skills"; INSTR_TEMPLATE="{target}/CLAUDE.md"
SKILLS_TEMPLATE_USER="{home}/skills"; INSTR_TEMPLATE_USER="{home}/CLAUDE.md"
ADAPTER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../_common.sh
_WRAPPER_ADAPTER_DIR="$ADAPTER_DIR"
. "$ADAPTER_DIR/../_common.sh"
ADAPTER_DIR="$_WRAPPER_ADAPTER_DIR"
dinomem_adapter_uninstall "$@"
