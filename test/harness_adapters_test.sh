#!/usr/bin/env bash
# harness_adapters_test.sh -- first-class native adapters (claude-code, codex,
# cursor, hermes, openai-agents-sdk): install/verify/idempotency/uninstall in
# temp dirs, plus --harness dispatch and auto-detection. Fully sandboxed.
set -u
R="$(cd "$(dirname "$0")/.." && pwd)"
pass=0; failn=0
t() { if eval "$2"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; failn=$((failn+1)); fi; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
WS="$T/workspace"; mkdir -p "$WS/memory" "$WS/tools"
# Stub neuron tool so SDK impl calls have something real to run.
printf 'import sys; print("stub hybrid_recall", " ".join(sys.argv[1:]))\n' > "$WS/tools/hybrid_recall.py"

sha() { python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$1"; }

# run_adapter <harness> <target> <home-flag...> -- checks the full lifecycle.
# Extra env: INSTR (instruction file), SKILLS (skills dir), MARKER.
run_adapter() {
  local h="$1" tg="$2"; shift 2
  local -a EXTRA=("$@")
  mkdir -p "$tg"
  printf '# Memory\ncurated\n' > "$tg/MEMORY.md"
  local mem_before; mem_before="$(sha "$tg/MEMORY.md")"
  t "$h dry-run writes nothing" \
    'bash "$R/adapters/'"$h"'/install.sh" --workspace "$WS" --target "'"$tg"'" "${EXTRA[@]}" --dry-run >/dev/null 2>&1 && [ ! -e "'"$SKILLS"'" ] && [ ! -e "'"$INSTR"'" ]'
  t "$h warns when base adapter missing" \
    'bash "$R/adapters/'"$h"'/install.sh" --workspace "$WS" --target "'"$tg"'" "${EXTRA[@]}" --dry-run 2>&1 | grep -q "WARNING: no dinomem base"'
  t "$h install succeeds" \
    'bash "$R/adapters/'"$h"'/install.sh" --workspace "$WS" --target "'"$tg"'" "${EXTRA[@]}" >/dev/null 2>&1'
  t "$h skills installed with exact CLIs + owner gate" \
    '[ -f "'"$SKILLS"'/neuron-tools/SKILL.md" ] && grep -q "tools/hybrid_recall.py" "'"$SKILLS"'/neuron-tools/SKILL.md" && grep -qi "owner-only" "'"$SKILLS"'/neuron-tools/SKILL.md"'
  t "$h verify passes" \
    'bash "$R/adapters/'"$h"'/verify.sh" --target "'"$tg"'" "${EXTRA[@]}" >/dev/null'
  t "$h re-install idempotent (block exactly once)" \
    'bash "$R/adapters/'"$h"'/install.sh" --workspace "$WS" --target "'"$tg"'" "${EXTRA[@]}" >/dev/null 2>&1 && [ "$(grep -c "BEGIN dinomem-neuron-'"$h"'-adapter" "'"$INSTR"'")" = 1 ]'
  t "$h MEMORY.md untouched" '[ "$(sha "'"$tg"'/MEMORY.md")" = "'"$mem_before"'" ]'
  t "$h config change needs --force" \
    '! bash "$R/adapters/'"$h"'/install.sh" --workspace "$T" --target "'"$tg"'" "${EXTRA[@]}" >/dev/null 2>&1'
  t "$h config change with --force backs up config" \
    'bash "$R/adapters/'"$h"'/install.sh" --workspace "$T" --target "'"$tg"'" "${EXTRA[@]}" --force >/dev/null 2>&1 && ls "'"$SKILLS"'/dinomem-neuron-'"$h"'/config.json.bak."* >/dev/null 2>&1'
  # restore original workspace config for uninstall checks
  bash "$R/adapters/$h/install.sh" --workspace "$WS" --target "$tg" "${EXTRA[@]}" --force >/dev/null 2>&1
  t "$h uninstall dry-run keeps files" \
    'bash "$R/adapters/'"$h"'/uninstall.sh" --target "'"$tg"'" "${EXTRA[@]}" --dry-run >/dev/null && grep -q "BEGIN dinomem-neuron-'"$h"'-adapter" "'"$INSTR"'"'
  t "$h uninstall cleans up, keeps MEMORY.md" \
    'bash "$R/adapters/'"$h"'/uninstall.sh" --target "'"$tg"'" "${EXTRA[@]}" >/dev/null && { [ ! -e "'"$INSTR"'" ] || ! grep -q "BEGIN dinomem-neuron-'"$h"'-adapter" "'"$INSTR"'"; } && [ ! -e "'"$SKILLS"'/dinomem-neuron-'"$h"'" ] && [ -f "'"$tg"'/MEMORY.md" ]'
}

# Claude Code: project CLAUDE.md + .claude/skills
INSTR="$T/cc/CLAUDE.md" SKILLS="$T/cc/.claude/skills" run_adapter claude-code "$T/cc"
# Claude Code user scope
mkdir -p "$T/cc-home"
t "claude-code --user scope" \
  'bash "$R/adapters/claude-code/install.sh" --workspace "$WS" --target "$T/cc" --claude-home "$T/cc-home" --user >/dev/null 2>&1 && [ -f "$T/cc-home/skills/neuron-tools/SKILL.md" ] && grep -q "claude-code-adapter" "$T/cc-home/CLAUDE.md" && bash "$R/adapters/claude-code/verify.sh" --target "$T/cc" --claude-home "$T/cc-home" --user >/dev/null && bash "$R/adapters/claude-code/uninstall.sh" --target "$T/cc" --claude-home "$T/cc-home" --user >/dev/null'

# Codex: project AGENTS.md + $CODEX_HOME/skills
mkdir -p "$T/codex-home"
INSTR="$T/codex/AGENTS.md" SKILLS="$T/codex-home/skills" run_adapter codex "$T/codex" --codex-home "$T/codex-home"

# Cursor: .cursor/rules/*.mdc alwaysApply + .cursor/skills
INSTR="$T/cursor/.cursor/rules/dinomem-neuron.mdc" SKILLS="$T/cursor/.cursor/skills" run_adapter cursor "$T/cursor"
t "cursor rule frontmatter alwaysApply" \
  'bash "$R/adapters/cursor/install.sh" --workspace "$WS" --target "$T/cursor" >/dev/null 2>&1 && head -5 "$T/cursor/.cursor/rules/dinomem-neuron.mdc" | grep -q "alwaysApply: true" && bash "$R/adapters/cursor/uninstall.sh" --target "$T/cursor" >/dev/null && [ ! -e "$T/cursor/.cursor/rules/dinomem-neuron.mdc" ]'

# Hermes: project AGENTS.md + $HERMES_HOME/skills/dinomem (category)
mkdir -p "$T/hermes-home"
INSTR="$T/hermes/AGENTS.md" SKILLS="$T/hermes-home/skills/dinomem" run_adapter hermes "$T/hermes" --hermes-home "$T/hermes-home"

# OpenAI Agents SDK: package dir with tools module + example + instructions
INSTR="$T/sdk/dinomem-neuron-openai-agents-sdk/instructions.md" \
SKILLS="$T/sdk/dinomem-neuron-openai-agents-sdk/skills" run_adapter openai-agents-sdk "$T/sdk"
bash "$R/adapters/openai-agents-sdk/install.sh" --workspace "$WS" --target "$T/sdk" >/dev/null 2>&1
t "sdk module + example installed" \
  '[ -f "$T/sdk/dinomem-neuron-openai-agents-sdk/dinomem_neuron_tools.py" ] && [ -f "$T/sdk/dinomem-neuron-openai-agents-sdk/example_agent.py" ] && [ -f "$T/sdk/dinomem-neuron-openai-agents-sdk/requirements.txt" ]'
t "sdk tools: owner gate refuses without env, runs with it" \
  'cd "$T/sdk/dinomem-neuron-openai-agents-sdk" && python3 -c "
import dinomem_neuron_tools as m
assert m.session_search_impl(\"x\").startswith(\"REFUSED\"), m.session_search_impl(\"x\")
assert m.data_query_impl(\"DELETE FROM t\").startswith(\"REFUSED\")
import os; os.environ[\"DINOMEM_NEURON_OWNER_LANE\"] = \"1\"
out = m.hybrid_recall_impl(\"pricing\", 3)
assert \"stub hybrid_recall\" in out and \"--k 3\" in out, out
assert len(m.NEURON_TOOLS) == 5
assert \"owner-only\" in m.memory_instructions()
hooks = m.DinomemMemoryHooks()
print(\"sdk ok\")
"'
t "sdk uninstall removes module + example" \
  'bash "$R/adapters/openai-agents-sdk/uninstall.sh" --target "$T/sdk" >/dev/null && [ ! -e "$T/sdk/dinomem-neuron-openai-agents-sdk/dinomem_neuron_tools.py" ] && [ ! -e "$T/sdk/dinomem-neuron-openai-agents-sdk/example_agent.py" ]'

# Dispatch: each harness delegates (dry-run), chatgpt fails closed, invalid rejected.
for h in claude-code codex cursor hermes openai-agents-sdk; do
  mkdir -p "$T/dispatch-$h"
  t "dispatch --harness $h delegates" \
    'bash "$R/scripts/install.sh" --harness '"$h"' --workspace "$WS" --target "$T/dispatch-'"$h"'" --dry-run 2>/dev/null | grep -q "adapter v"'
done
t "dispatch alias claude" \
  'bash "$R/scripts/install.sh" --harness claude --workspace "$WS" --target "$T/dispatch-claude-code" --dry-run 2>/dev/null | grep -q "Claude Code adapter"'
t "dispatch chatgpt fails closed with pointer" \
  '! bash "$R/scripts/install.sh" --harness chatgpt --workspace "$WS" >/dev/null 2>&1 && bash "$R/scripts/install.sh" --harness chatgpt 2>&1 | grep -q "adapters/chatgpt/README.md"'
t "dispatch invalid harness rejected" '! bash "$R/scripts/install.sh" --harness bogus >/dev/null 2>&1'
t "dispatch uninstall delegates" \
  'bash "$R/adapters/cursor/install.sh" --workspace "$WS" --target "$T/cursor" >/dev/null 2>&1 && bash "$R/scripts/uninstall.sh" --harness cursor --target "$T/cursor" >/dev/null && [ ! -e "$T/cursor/.cursor/skills/dinomem-neuron-cursor" ]'

# Auto-detection: exactly one harness home present -> that harness; two -> fail
# closed; none -> fail closed; generic/sdk never auto-selected.
BIN="$T/bin"; mkdir -p "$BIN"
for c in bash cat dirname python3 grep mkdir cp rm ls; do ln -sf "$(command -v $c)" "$BIN/$c"; done
auto_env() { env -i HOME="$1" PATH="$BIN" bash "$R/scripts/install.sh" --harness auto --workspace "$WS" --target "$T/dispatch-codex" --dry-run; }
mkdir -p "$T/auto-codex/.codex"
t "auto detects codex only" 'auto_env "$T/auto-codex" 2>/dev/null | grep -q "Codex adapter"'
mkdir -p "$T/auto-claude/.claude"
t "auto detects claude-code only" 'auto_env "$T/auto-claude" 2>/dev/null | grep -q "Claude Code adapter"'
mkdir -p "$T/auto-two/.codex" "$T/auto-two/.cursor"
t "auto ambiguous fails closed" '! auto_env "$T/auto-two" >/dev/null 2>&1'
mkdir -p "$T/auto-none"
t "auto none fails closed (generic/sdk never auto)" '! auto_env "$T/auto-none" >/dev/null 2>&1'

echo "passed=$pass failed=$failn"
[ "$failn" -eq 0 ]
