#!/usr/bin/env bash
# dinomem-neuron OpenAI Agents SDK adapter — first-class native adapter.
# Thin wrapper: shared logic in adapters/_common.sh (idempotent, marker-bounded
# instruction block with backup, config backup on change, MEMORY.md untouched,
# no cron jobs created). See adapters/openai-agents-sdk/README.md.
set -euo pipefail
HARNESS="openai-agents-sdk"; DISPLAY="OpenAI Agents SDK"
HOME_FLAG=""; HOME_DEFAULT="$HOME"
SKILLS_TEMPLATE="{target}/dinomem-neuron-openai-agents-sdk/skills"; INSTR_TEMPLATE="{target}/dinomem-neuron-openai-agents-sdk/instructions.md"
SKILLS_TEMPLATE_USER=""; INSTR_TEMPLATE_USER=""
EXTRA_COPIES="dinomem_neuron_tools.py:{target}/dinomem-neuron-openai-agents-sdk/dinomem_neuron_tools.py example_agent.py:{target}/dinomem-neuron-openai-agents-sdk/example_agent.py requirements.txt:{target}/dinomem-neuron-openai-agents-sdk/requirements.txt"
VERIFY_PY_TEMPLATE="{target}/dinomem-neuron-openai-agents-sdk/dinomem_neuron_tools.py"
ADAPTER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../_common.sh
_WRAPPER_ADAPTER_DIR="$ADAPTER_DIR"
. "$ADAPTER_DIR/../_common.sh"
ADAPTER_DIR="$_WRAPPER_ADAPTER_DIR"
dinomem_adapter_uninstall "$@"
