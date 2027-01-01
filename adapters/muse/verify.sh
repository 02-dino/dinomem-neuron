#!/usr/bin/env bash
# dinomem-neuron Muse adapter verifier. Read-only.
set -u
REPO="dinomem-neuron"
MUSE_HOME="${MUSE_HOME:-$HOME}"; SKIP_REMOTE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --muse-home) MUSE_HOME="${2:-}"; shift 2 ;;
    --skip-remote-check) SKIP_REMOTE=1; shift ;;
    -h|--help) echo "Usage: bash adapters/muse/verify.sh [--muse-home DIR] [--skip-remote-check]"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
SKILLS_DEST="$MUSE_HOME/workspace/custom-skills"
CONFIG="$SKILLS_DEST/$REPO-muse/config.json"
FAIL=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; FAIL=1; }

for s in neuron-tools retrieval-routing project-notes note-claim dinomem-debug synthesize-from-doc; do
  [ -f "$SKILLS_DEST/$s/SKILL.md" ] && pass "skill $s installed" || fail "skill $s missing"
done
[ -f "$SKILLS_DEST/$REPO-muse/schedules.md" ] && pass "schedules doc present" || fail "schedules doc missing"

MODE=""; TARGET=""; MEM_SHA=""; PRINC=""
if [ -f "$CONFIG" ]; then
  if read -r MODE TARGET MEM_SHA PRINC <<EOF
$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); print(c.get("mode",""), c.get("workspace",""), c.get("memory_md_sha256_at_install") or "-", "1" if c.get("principles") else "0")' "$CONFIG" 2>/dev/null)
EOF
  then pass "config valid ($MODE $TARGET)"; else fail "config unreadable"; fi
else
  fail "config missing: $CONFIG"
fi

BEGIN="<!-- BEGIN $REPO-muse-adapter -->"
if [ -f "$MUSE_HOME/AGENTS.md" ]; then
  N="$(grep -c -F "$BEGIN" "$MUSE_HOME/AGENTS.md" || true)"
  [ "$N" = 1 ] && pass "AGENTS.md block present exactly once" || fail "AGENTS.md block count=$N"
else
  fail "AGENTS.md missing"
fi

if [ "$MODE" = local ] && [ -n "$TARGET" ]; then
  [ -d "$TARGET" ] && pass "local workspace reachable" || fail "local workspace missing: $TARGET"
  if [ "$PRINC" = 1 ]; then
    [ -f "$TARGET/principles/INDEX.md" ] && pass "principles/INDEX.md present" || fail "principles/INDEX.md missing in workspace"
  fi
elif [ "$MODE" = remote ] && [ -n "$TARGET" ]; then
  if [ "$SKIP_REMOTE" = 1 ]; then
    echo "SKIP remote workspace check"
  else
    HOST="${TARGET%%:*}"; RPATH="${TARGET#*:}"
    if ssh -o BatchMode=yes -o ConnectTimeout=10 ${DINOMEM_SSH_OPTS:-} "$HOST" "test -d '$RPATH'" 2>/dev/null; then
      pass "remote workspace reachable"
      if [ "$PRINC" = 1 ]; then
        # shellcheck disable=SC2086
        ssh -o BatchMode=yes -o ConnectTimeout=10 ${DINOMEM_SSH_OPTS:-} "$HOST" "test -f '$RPATH/principles/INDEX.md'" 2>/dev/null \
          && pass "principles/INDEX.md present" || fail "principles/INDEX.md missing in workspace"
      fi
    else
      fail "remote workspace unreachable: $TARGET"
    fi
  fi
fi

if [ -n "$MEM_SHA" ] && [ "$MEM_SHA" != "-" ] && [ -f "$MUSE_HOME/MEMORY.md" ]; then
  NOW="$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$MUSE_HOME/MEMORY.md")"
  [ "$NOW" = "$MEM_SHA" ] && pass "MEMORY.md unchanged since install" || echo "NOTE MEMORY.md changed since install (adapter never writes it; likely normal memory upkeep)"
fi
[ "$FAIL" = 0 ] && echo "VERIFY: OK" || echo "VERIFY: FAILED"
exit "$FAIL"
