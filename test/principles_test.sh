#!/usr/bin/env bash
# principles_test.sh -- optional starter principles layer: link-only index,
# --with-principles copy-if-absent on every local harness, verify/uninstall
# contract, and fresh-read grounding on every plan/review/job surface.
set -u
R="$(cd "$(dirname "$0")/.." && pwd)"
pass=0; failn=0
t() { if eval "$2"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; failn=$((failn+1)); fi; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

# Index is link-only and every link resolves; 16 principles + index.
t "index link-only, 16 links, all resolve" 'python3 - "$R/principles" <<PY
import os, re, sys
d = sys.argv[1]
lines = [l for l in open(os.path.join(d, "INDEX.md")).read().splitlines() if l.strip()]
links = [l for l in lines if re.fullmatch(r"- \[.+\]\([a-z0-9-]+\.md\)", l)]
assert len(lines) == len(links) + 1 and lines[0].startswith("#"), lines
assert len(links) == 16, len(links)
for l in links:
    assert os.path.isfile(os.path.join(d, re.search(r"\((.+)\)", l).group(1))), l
assert len([f for f in os.listdir(d) if f.endswith(".md")]) == 17
PY'

# Grounding surfaces: every adapter block/skill/schedules + canonical skill.
for h in claude-code codex cursor generic hermes muse openai-agents-sdk; do
  t "$h agents-block grounds in principles" 'grep -q "principles/INDEX.md" "$R/adapters/'"$h"'/agents-block.md"'
  t "$h project-notes grounds in principles" 'grep -q "principles/INDEX.md" "$R/adapters/'"$h"'/skills/project-notes/SKILL.md"'
  t "$h schedules: advancer/improver read fresh" 'grep -q "read workspace .principles/INDEX.md" "$R/adapters/'"$h"'/schedules.md" && grep -qi "fresh at the start of each run" "$R/adapters/'"$h"'/schedules.md"'
done
t "canonical project-notes plan self-review grounds" 'grep -q "Principles grounding" "$R/skills/project-notes/SKILL.md"'
t "OpenClaw advancer+improver prompts read principles fresh" \
  '[ "$(grep -c "PRINCIPLES (fresh" "$R/scripts/install.sh")" = 2 ]'
t "dispatch forwards --with-principles to all adapter kinds" \
  '[ "$(grep -c "with-principles" "$R/scripts/install.sh")" -ge 5 ]'

# Lifecycle per harness: dry-run writes nothing, install copies, edits are
# never overwritten, verify passes, uninstall keeps principles/.
run_harness() { # <harness> [extra args string]
  local h="$1" EXTRA="${2:-}"
  local ws="$T/ws-$h" tg="$T/tg-$h"
  mkdir -p "$ws/memory" "$tg"
  t "$h dry-run --with-principles writes nothing" \
    'bash "$R/adapters/'"$h"'/install.sh" --workspace "'"$ws"'" --target "'"$tg"'" $EXTRA --with-principles --dry-run >/dev/null 2>&1 && [ ! -e "'"$ws"'/principles" ]'
  t "$h install --with-principles copies set" \
    'bash "$R/adapters/'"$h"'/install.sh" --workspace "'"$ws"'" --target "'"$tg"'" $EXTRA --with-principles >/dev/null 2>&1 && [ -f "'"$ws"'/principles/INDEX.md" ] && [ "$(ls "'"$ws"'/principles" | wc -l)" = 17 ]'
  echo "user edit marker" >> "$ws/principles/measure-before-claiming.md"
  t "$h re-install without flag keeps edits + config" \
    'bash "$R/adapters/'"$h"'/install.sh" --workspace "'"$ws"'" --target "'"$tg"'" $EXTRA >/dev/null 2>&1 && grep -q "user edit marker" "'"$ws"'/principles/measure-before-claiming.md"'
  t "$h verify passes with principles" \
    'bash "$R/adapters/'"$h"'/verify.sh" --target "'"$tg"'" $EXTRA >/dev/null 2>&1'
  t "$h uninstall keeps principles" \
    'bash "$R/adapters/'"$h"'/uninstall.sh" --target "'"$tg"'" $EXTRA >/dev/null 2>&1 && [ -f "'"$ws"'/principles/INDEX.md" ]'
}
# Muse has no --target; handle it separately below.
run_harness claude-code
mkdir -p "$T/codex-home" "$T/hermes-home"
run_harness codex "--codex-home $T/codex-home"
run_harness cursor
run_harness hermes "--hermes-home $T/hermes-home"
run_harness openai-agents-sdk
run_harness generic

# Muse: --muse-home instead of --target.
WS="$T/ws-muse"; MH="$T/muse-home"; mkdir -p "$WS/memory" "$MH"
t "muse dry-run --with-principles writes nothing" \
  'bash "$R/adapters/muse/install.sh" --workspace "$WS" --muse-home "$MH" --with-principles --dry-run >/dev/null 2>&1 && [ ! -e "$WS/principles" ]'
t "muse install --with-principles copies set" \
  'bash "$R/adapters/muse/install.sh" --workspace "$WS" --muse-home "$MH" --with-principles >/dev/null 2>&1 && [ "$(ls "$WS/principles" | wc -l)" = 17 ]'
echo "user edit marker" >> "$WS/principles/measure-before-claiming.md"
t "muse re-install keeps edits, verify passes" \
  'bash "$R/adapters/muse/install.sh" --workspace "$WS" --muse-home "$MH" >/dev/null 2>&1 && grep -q "user edit marker" "$WS/principles/measure-before-claiming.md" && bash "$R/adapters/muse/verify.sh" --muse-home "$MH" >/dev/null 2>&1'
t "muse uninstall keeps principles" \
  'bash "$R/adapters/muse/uninstall.sh" --muse-home "$MH" >/dev/null 2>&1 && [ -f "$WS/principles/INDEX.md" ]'

# Dispatch through scripts/install.sh forwards the flag (generic + muse).
WS="$T/ws-dispatch"; mkdir -p "$WS/memory" "$T/tg-dispatch"
t "dispatch generic --with-principles" \
  'bash "$R/scripts/install.sh" --harness generic --workspace "$WS" --target "$T/tg-dispatch" --with-principles >/dev/null 2>&1 && [ -f "$WS/principles/INDEX.md" ]'
WS="$T/ws-dispatch-muse"; mkdir -p "$WS/memory" "$T/mh-dispatch"
t "dispatch muse --with-principles" \
  'bash "$R/scripts/install.sh" --harness muse --workspace "$WS" --muse-home "$T/mh-dispatch" --with-principles >/dev/null 2>&1 && [ -f "$WS/principles/INDEX.md" ]'

echo "passed=$pass failed=$failn"
[ "$failn" -eq 0 ]
