#!/usr/bin/env bash
# dinomem-neuron generic adapter uninstaller. Removes wrapper skills, config,
# and the instruction-file block. Never touches workspace data or MEMORY.md.
set -euo pipefail
REPO="dinomem-neuron"
TARGET="$PWD"; SKILLS_DIR=""; INSTRUCTIONS=""; DRY_RUN=0
while [ $# -gt 0 ]; do
  case "$1" in
    --target) TARGET="${2:-}"; shift 2 ;;
    --skills-dir) SKILLS_DIR="${2:-}"; shift 2 ;;
    --instructions) INSTRUCTIONS="${2:-}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) echo "Usage: bash adapters/generic/uninstall.sh [--target DIR] [--skills-dir DIR] [--instructions FILE] [--dry-run]"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
[ -d "$TARGET" ] && TARGET="$(cd "$TARGET" && pwd)"
[ -n "$SKILLS_DIR" ] || SKILLS_DIR="$TARGET/skills"
case "$SKILLS_DIR" in /*) : ;; *) SKILLS_DIR="$TARGET/$SKILLS_DIR" ;; esac
CONFIG="$SKILLS_DIR/$REPO-generic/config.json"
if [ -z "$INSTRUCTIONS" ] && [ -f "$CONFIG" ]; then
  INSTRUCTIONS="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("instructions_file",""))' "$CONFIG" 2>/dev/null || true)"
fi
[ -n "$INSTRUCTIONS" ] || INSTRUCTIONS="$TARGET/AGENTS.md"
case "$INSTRUCTIONS" in /*) : ;; *) INSTRUCTIONS="$TARGET/$INSTRUCTIONS" ;; esac
for s in neuron-tools retrieval-routing project-notes note-claim dinomem-debug synthesize-from-doc "$REPO-generic"; do
  echo "remove $SKILLS_DIR/$s"
  [ "$DRY_RUN" = 1 ] || rm -rf "$SKILLS_DIR/$s"
done
echo "strip adapter block from $INSTRUCTIONS"
if [ "$DRY_RUN" != 1 ] && [ -f "$INSTRUCTIONS" ]; then
  python3 - "$INSTRUCTIONS" "<!-- BEGIN $REPO-generic-adapter -->" "<!-- END $REPO-generic-adapter -->" <<'PY'
import sys
path, begin, end = sys.argv[1:4]
text = open(path).read()
if begin in text and end in text:
    pre, rest = text.split(begin, 1)
    _, post = rest.split(end, 1)
    with open(path, "w") as f:
        f.write((pre.rstrip() + "\n" + post.lstrip("\n")) if pre.strip() else post.lstrip("\n"))
PY
fi
echo "workspace principles/ (if installed) kept — user-owned"
[ "$DRY_RUN" = 1 ] && echo "dry-run: nothing removed" || echo "uninstalled (workspace data and MEMORY.md untouched)"
