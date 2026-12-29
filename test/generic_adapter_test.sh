#!/usr/bin/env bash
# generic_adapter_test.sh -- generic adapter install/verify/idempotency/
# uninstall, plus --harness generic dispatch. Fully sandboxed in mktemp.
set -u
R="$(cd "$(dirname "$0")/.." && pwd)"
pass=0; failn=0
t() { if eval "$2"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; failn=$((failn+1)); fi; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
TG="$T/project"; WS="$T/workspace"
mkdir -p "$TG" "$WS/memory"
printf '# Memory\ncurated\n' > "$TG/MEMORY.md"
printf '# Instructions\n' > "$TG/AGENTS.md"
MEM_BEFORE="$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$TG/MEMORY.md")"

t "dry-run writes nothing" 'bash "$R/adapters/generic/install.sh" --workspace "$WS" --target "$TG" --dry-run >/dev/null 2>&1 && [ ! -e "$TG/skills" ] && ! grep -q "generic-adapter" "$TG/AGENTS.md"'
t "warns when base adapter missing" 'bash "$R/adapters/generic/install.sh" --workspace "$WS" --target "$TG" --dry-run 2>&1 | grep -q "WARNING: no dinomem base"'
t "install succeeds" 'bash "$R/adapters/generic/install.sh" --workspace "$WS" --target "$TG" >/dev/null 2>&1'
t "verify passes" 'bash "$R/adapters/generic/verify.sh" --target "$TG" >/dev/null'
t "re-install idempotent" 'bash "$R/adapters/generic/install.sh" --workspace "$WS" --target "$TG" >/dev/null 2>&1 && [ "$(grep -c "BEGIN dinomem-neuron-generic-adapter" "$TG/AGENTS.md")" = 1 ]'
t "MEMORY.md untouched" '[ "$(python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],\"rb\").read()).hexdigest())" "$TG/MEMORY.md")" = "$MEM_BEFORE" ]'
t "config change needs --force" '! bash "$R/adapters/generic/install.sh" --workspace "$T" --target "$TG" >/dev/null 2>&1'
t "skills are harness-neutral" '! grep -riq "muse\|openclaw" "$TG/skills/neuron-tools" "$TG/skills/retrieval-routing" "$TG/skills/project-notes" "$TG/skills/note-claim" "$TG/skills/dinomem-debug" "$TG/skills/synthesize-from-doc"'
t "uninstall dry-run keeps files" 'bash "$R/adapters/generic/uninstall.sh" --target "$TG" --dry-run >/dev/null && grep -q "generic-adapter" "$TG/AGENTS.md"'
t "uninstall cleans up" 'bash "$R/adapters/generic/uninstall.sh" --target "$TG" >/dev/null && ! grep -q "BEGIN dinomem-neuron-generic-adapter" "$TG/AGENTS.md" && [ ! -e "$TG/skills/dinomem-neuron-generic" ] && [ -f "$TG/MEMORY.md" ]'

# Custom skills dir + instruction file.
TG2="$T/project2"; mkdir -p "$TG2"
t "custom skills/instructions install" 'bash "$R/adapters/generic/install.sh" --workspace "$WS" --target "$TG2" --skills-dir .agent/skills --instructions CLAUDE.md >/dev/null 2>&1 && [ -f "$TG2/.agent/skills/neuron-tools/SKILL.md" ] && grep -q "generic-adapter" "$TG2/CLAUDE.md"'
t "custom verify via config" 'bash "$R/adapters/generic/verify.sh" --target "$TG2" --skills-dir .agent/skills >/dev/null'
t "custom uninstall via config" 'bash "$R/adapters/generic/uninstall.sh" --target "$TG2" --skills-dir .agent/skills >/dev/null && ! grep -q "generic-adapter" "$TG2/CLAUDE.md"'

# Dispatch.
TG3="$T/project3"; mkdir -p "$TG3"
t "dispatch --harness generic delegates" 'bash "$R/scripts/install.sh" --harness generic --workspace "$WS" --target "$TG3" --dry-run 2>/dev/null | grep -q "generic adapter"'
t "dispatch generic ignores openclaw-only flag" 'bash "$R/scripts/install.sh" --harness generic --workspace "$WS" --target "$TG3" --agent-id x --dry-run 2>&1 | grep -q "ignoring OpenClaw-only flag"'
BIN="$T/bin"; mkdir -p "$BIN"
for c in bash cat dirname python3 grep mkdir cp rm ls; do ln -sf "$(command -v $c)" "$BIN/$c"; done
AUTO_N="$T/auto-none"; mkdir -p "$AUTO_N"
t "dispatch auto never selects generic" '! HOME="$AUTO_N" OPENCLAW_WORKSPACE= MUSE_HOME= PATH="$BIN" bash "$R/scripts/install.sh" --harness auto --workspace "$WS" --target "$TG3" --dry-run >/dev/null 2>&1'

echo "passed=$pass failed=$failn"
[ "$failn" -eq 0 ]
