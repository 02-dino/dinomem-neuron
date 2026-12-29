#!/usr/bin/env bash
# muse_adapter_test.sh -- Muse adapter install/verify/idempotency/uninstall,
# plus --harness dispatch in scripts/install.sh. Fully sandboxed in mktemp.
set -u
R="$(cd "$(dirname "$0")/.." && pwd)"
pass=0; failn=0
t() { if eval "$2"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; failn=$((failn+1)); fi; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
MH="$T/muse-home"; WS="$T/workspace"
mkdir -p "$MH" "$WS/memory"
printf '# Memory\ncurated\n' > "$MH/MEMORY.md"
MEM_BEFORE="$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$MH/MEMORY.md")"

t "dry-run writes nothing" 'bash "$R/adapters/muse/install.sh" --workspace "$WS" --muse-home "$MH" --dry-run >/dev/null && [ ! -e "$MH/AGENTS.md" ] && [ ! -e "$MH/workspace" ]'
t "install succeeds" 'bash "$R/adapters/muse/install.sh" --workspace "$WS" --muse-home "$MH" >/dev/null'
t "verify passes" 'bash "$R/adapters/muse/verify.sh" --muse-home "$MH" >/dev/null'
t "re-install idempotent" 'bash "$R/adapters/muse/install.sh" --workspace "$WS" --muse-home "$MH" >/dev/null && [ "$(grep -c "BEGIN dinomem-neuron-muse-adapter" "$MH/AGENTS.md")" = 1 ]'
t "MEMORY.md untouched" '[ "$(python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],\"rb\").read()).hexdigest())" "$MH/MEMORY.md")" = "$MEM_BEFORE" ]'
t "config change needs --force" '! bash "$R/adapters/muse/install.sh" --workspace "$T" --muse-home "$MH" >/dev/null 2>&1'
t "uninstall dry-run keeps files" 'bash "$R/adapters/muse/uninstall.sh" --muse-home "$MH" --dry-run >/dev/null && [ -f "$MH/AGENTS.md" ]'
t "uninstall cleans up" 'bash "$R/adapters/muse/uninstall.sh" --muse-home "$MH" >/dev/null && ! grep -q "BEGIN dinomem-neuron-muse-adapter" "$MH/AGENTS.md" && [ ! -e "$MH/workspace/custom-skills/dinomem-neuron-muse" ]'

# Harness dispatch: muse delegation (dry-run), auto detection, ambiguity.
MH2="$T/muse-home-2"; mkdir -p "$MH2"
t "dispatch --harness muse delegates" 'bash "$R/scripts/install.sh" --harness muse --workspace "$WS" --muse-home "$MH2" --dry-run | grep -q "Muse adapter"'
BIN="$T/bin"; mkdir -p "$BIN"
for c in bash cat dirname python3 grep mkdir cp rm ls; do ln -sf "$(command -v $c)" "$BIN/$c"; done
AUTO_M="$T/auto-muse"; mkdir -p "$AUTO_M/workspace/custom-skills"
t "dispatch auto detects muse" 'HOME="$AUTO_M" OPENCLAW_WORKSPACE= MUSE_HOME= PATH="$BIN" bash "$R/scripts/install.sh" --harness auto --workspace "$WS" --muse-home "$MH2" --dry-run | grep -q "Muse adapter"'
AUTO_B="$T/auto-both"; mkdir -p "$AUTO_B/workspace/custom-skills" "$AUTO_B/.openclaw"
t "dispatch auto ambiguous fails closed" '! HOME="$AUTO_B" OPENCLAW_WORKSPACE= MUSE_HOME= PATH="$BIN" bash "$R/scripts/install.sh" --harness auto --workspace "$WS" --dry-run >/dev/null 2>&1'
AUTO_N="$T/auto-none"; mkdir -p "$AUTO_N"
t "dispatch auto neither fails closed" '! HOME="$AUTO_N" OPENCLAW_WORKSPACE= MUSE_HOME= PATH="$BIN" bash "$R/scripts/install.sh" --harness auto --workspace "$WS" --dry-run >/dev/null 2>&1'
t "dispatch invalid harness rejected" '! bash "$R/scripts/install.sh" --harness bogus >/dev/null 2>&1'

echo "passed=$pass failed=$failn"
[ "$failn" -eq 0 ]
