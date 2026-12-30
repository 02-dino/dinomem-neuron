#!/usr/bin/env bash
# dinomem-neuron Codex adapter — first-class native adapter.
# Thin wrapper: shared logic in adapters/_common.sh (idempotent, marker-bounded
# instruction block with backup, config backup on change, MEMORY.md untouched,
# no cron jobs created). See adapters/codex/README.md.
set -euo pipefail
HARNESS="codex"; DISPLAY="Codex"
HOME_FLAG="--codex-home"; HOME_DEFAULT="${CODEX_HOME:-$HOME/.codex}"
SKILLS_TEMPLATE="{home}/skills"; INSTR_TEMPLATE="{target}/AGENTS.md"
SKILLS_TEMPLATE_USER="{home}/skills"; INSTR_TEMPLATE_USER="{home}/AGENTS.md"
ADAPTER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../_common.sh
_WRAPPER_ADAPTER_DIR="$ADAPTER_DIR"
. "$ADAPTER_DIR/../_common.sh"
ADAPTER_DIR="$_WRAPPER_ADAPTER_DIR"
dinomem_adapter_uninstall "$@"
