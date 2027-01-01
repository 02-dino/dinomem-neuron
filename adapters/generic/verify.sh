#!/usr/bin/env bash
# dinomem-neuron generic adapter verifier. Read-only.
set -u
REPO="dinomem-neuron"
TARGET="$PWD"; SKILLS_DIR=""; INSTRUCTIONS=""; SKIP_REMOTE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --target) TARGET="${2:-}"; shift 2 ;;
    --skills-dir) SKILLS_DIR="${2:-}"; shift 2 ;;
    --instructions) INSTRUCTIONS="${2:-}"; shift 2 ;;
    --skip-remote-check) SKIP_REMOTE=1; shift ;;
    -h|--help) echo "Usage: bash adapters/generic/verify.sh [--target DIR] [--skills-dir DIR] [--instructions FILE] [--skip-remote-check]"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
[ -d "$TARGET" ] && TARGET="$(cd "$TARGET" && pwd)"
[ -n "$SKILLS_DIR" ] || SKILLS_DIR="$TARGET/skills"
case "$SKILLS_DIR" in /*) : ;; *) SKILLS_DIR="$TARGET/$SKILLS_DIR" ;; esac
CONFIG="$SKILLS_DIR/$REPO-generic/config.json"
FAIL=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; FAIL=1; }

for s in neuron-tools retrieval-routing project-notes note-claim dinomem-debug synthesize-from-doc; do
  [ -f "$SKILLS_DIR/$s/SKILL.md" ] && pass "skill $s installed" || fail "skill $s missing"
done
[ -f "$SKILLS_DIR/$REPO-generic/schedules.md" ] && pass "schedules doc present" || fail "schedules doc missing"

MODE=""; WS_TARGET=""; MEM_SHA=""; CFG_INSTRUCTIONS=""; PRINC=""
if [ -f "$CONFIG" ]; then
  if read -r MODE WS_TARGET MEM_SHA CFG_INSTRUCTIONS PRINC <<EOF
$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); print(c.get("mode",""), c.get("workspace",""), c.get("memory_md_sha256_at_install") or "-", c.get("instructions_file",""), "1" if c.get("principles") else "0")' "$CONFIG" 2>/dev/null)
EOF
  then pass "config valid ($MODE $WS_TARGET)"; else fail "config unreadable"; fi
else
  fail "config missing: $CONFIG"
fi
[ -n "$INSTRUCTIONS" ] || INSTRUCTIONS="$CFG_INSTRUCTIONS"
[ -n "$INSTRUCTIONS" ] || INSTRUCTIONS="$TARGET/AGENTS.md"
case "$INSTRUCTIONS" in /*) : ;; *) INSTRUCTIONS="$TARGET/$INSTRUCTIONS" ;; esac

BEGIN="<!-- BEGIN $REPO-generic-adapter -->"
if [ -f "$INSTRUCTIONS" ]; then
  N="$(grep -c -F "$BEGIN" "$INSTRUCTIONS" || true)"
  [ "$N" = 1 ] && pass "instruction block present exactly once" || fail "instruction block count=$N"
else
  fail "instruction file missing: $INSTRUCTIONS"
fi

if [ "$MODE" = local ] && [ -n "$WS_TARGET" ]; then
  [ -d "$WS_TARGET" ] && pass "local workspace reachable" || fail "local workspace missing: $WS_TARGET"
  if [ "$PRINC" = 1 ]; then
    [ -f "$WS_TARGET/principles/INDEX.md" ] && pass "principles/INDEX.md present" || fail "principles/INDEX.md missing in workspace"
  fi
elif [ "$MODE" = remote ] && [ -n "$WS_TARGET" ]; then
  if [ "$SKIP_REMOTE" = 1 ]; then
    echo "SKIP remote workspace check"
  else
    HOST="${WS_TARGET%%:*}"; RPATH="${WS_TARGET#*:}"
    if ssh -o BatchMode=yes -o ConnectTimeout=10 ${DINOMEM_SSH_OPTS:-} "$HOST" "test -d '$RPATH'" 2>/dev/null; then
      pass "remote workspace reachable"
      if [ "$PRINC" = 1 ]; then
        # shellcheck disable=SC2086
        ssh -o BatchMode=yes -o ConnectTimeout=10 ${DINOMEM_SSH_OPTS:-} "$HOST" "test -f '$RPATH/principles/INDEX.md'" 2>/dev/null \
          && pass "principles/INDEX.md present" || fail "principles/INDEX.md missing in workspace"
      fi
    else
      fail "remote workspace unreachable: $WS_TARGET"
    fi
  fi
fi

if [ -n "$MEM_SHA" ] && [ "$MEM_SHA" != "-" ] && [ -f "$TARGET/MEMORY.md" ]; then
  NOW="$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$TARGET/MEMORY.md")"
  [ "$NOW" = "$MEM_SHA" ] && pass "MEMORY.md unchanged since install" || echo "NOTE MEMORY.md changed since install (adapter never writes it; likely normal memory upkeep)"
fi
[ "$FAIL" = 0 ] && echo "VERIFY: OK" || echo "VERIFY: FAILED"
exit "$FAIL"
