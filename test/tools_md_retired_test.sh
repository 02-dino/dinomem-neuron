#!/usr/bin/env bash
# tools_md_retired_test.sh — neuron must ship its tool spec as a SKILL, never TOOLS.md.
# WHY (2026-12-20): OpenClaw retired TOOLS.md ("skills define how tools work").
# Pins: no TOOLS.md wiring, legacy block retired, every tool that used to be in
# the TOOLS.md block has a section in skills/neuron-tools, and AGENTS.md carries
# the one-line WHEN for that skill.
set -uo pipefail
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
rc=0
pass(){ echo "PASS $*"; }; fl(){ echo "FAIL $*"; rc=1; }
I="$R/scripts/install.sh"; S="$R/skills/neuron-tools/SKILL.md"

grep -qE 'wire_managed_block "\$TOOLS"|DINOMEM_NEURON_TOOLS_BODY' "$I" && fl "install.sh still wires TOOLS.md" || pass "install.sh does not wire TOOLS.md"
grep -q 'retire_tools_md_block "\$WS" "\$BEGIN" "\$END" "dinomem-neuron"' "$I" && pass "install.sh retires legacy block" || fl "retire call missing"
cmp -s "$R/lib/retire_tools_md.sh" "$R/../dinomem/lib/retire_tools_md.sh" 2>/dev/null \
  && pass "retire_tools_md.sh identical to base copy" \
  || { [ -d "$R/../dinomem" ] && fl "retire_tools_md.sh drifted from base" || pass "base checkout absent (drift check skipped)"; }

[ -f "$S" ] && pass "skills/neuron-tools exists" || fl "skills/neuron-tools missing"
head -5 "$S" | grep -q '^name: neuron-tools$' && pass "frontmatter name" || fl "frontmatter name"
for t in session_search docs_search data_query data_register code_graph code_query; do
  grep -q "^## $t$" "$S" && pass "spec: $t" || fl "spec missing: $t"
done
grep -q '^  neuron-tools: ' "$I" && pass "AGENTS.md block carries neuron-tools trigger" || fl "AGENTS.md trigger missing"
grep -q 'retired TOOLS.md still carries the dinomem-neuron block' "$I" && pass "self-check asserts block gone" || fl "self-check not updated"
git -C "$R" ls-files --error-unmatch TOOLS.md >/dev/null 2>&1 && fl "repo tracks a TOOLS.md" || pass "repo ships no TOOLS.md"
exit $rc
