#!/usr/bin/env bash
# dinomem-neuron Cursor adapter — first-class native adapter.
# Thin wrapper: shared logic in adapters/_common.sh (idempotent, marker-bounded
# instruction block with backup, config backup on change, MEMORY.md untouched,
# no cron jobs created). See adapters/cursor/README.md.
set -euo pipefail
HARNESS="cursor"; DISPLAY="Cursor"
HOME_FLAG="--cursor-home"; HOME_DEFAULT="$HOME/.cursor"
SKILLS_TEMPLATE="{target}/.cursor/skills"; INSTR_TEMPLATE="{target}/.cursor/rules/dinomem-neuron.mdc"
SKILLS_TEMPLATE_USER="{home}/skills"; INSTR_TEMPLATE_USER="{home}/rules/dinomem-neuron.mdc"
INSTR_FRONTMATTER=$'---\ndescription: dinomem-neuron memory routing (owner-only corpus gate)\nalwaysApply: true\n---\n'
ADAPTER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../_common.sh
_WRAPPER_ADAPTER_DIR="$ADAPTER_DIR"
. "$ADAPTER_DIR/../_common.sh"
ADAPTER_DIR="$_WRAPPER_ADAPTER_DIR"
dinomem_adapter_uninstall "$@"
