#!/usr/bin/env bash
# dinomem-neuron generic adapter installer (see docs/HARNESS.md).
# For any shell-capable agent harness. Installs wrapper skills, config, and
# a marker-bounded instruction block pointing at an existing
# dinomem-neuron workspace (local path or SSH remote). It does NOT install
# Docker/TEI, patch any
# harness config, register crons/timers, or touch MEMORY.md.
# Requires the dinomem base adapter/config for the same harness (warns if absent).
# Idempotent: safe to re-run.
set -euo pipefail

REPO="dinomem-neuron"
ADAPTER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$ADAPTER_DIR/../.." && pwd)"
VERSION="$(cat "$REPO_DIR/VERSION" 2>/dev/null || echo unknown)"
WORKSPACE=""; REMOTE=""; TARGET="$PWD"; SKILLS_DIR=""; INSTRUCTIONS=""
DRY_RUN=0; FORCE=0; WITH_PRINCIPLES=0

usage() {
  cat <<EOF
Usage: bash adapters/generic/install.sh (--workspace PATH | --remote user@host:PATH)
         [--target DIR] [--skills-dir DIR] [--instructions FILE] [--with-principles] [--dry-run] [--force]

  --workspace PATH   Local dinomem-neuron workspace (the directory containing memory/)
  --remote TARGET    SSH remote workspace, form user@host:/absolute/path
  --target DIR       Agent/project directory to install into (default: \$PWD)
  --skills-dir DIR   Where wrapper skills go (default: <target>/skills)
  --instructions FILE Instruction file for the marker block, absolute or
                     relative to --target (default: AGENTS.md)
  --dry-run          Print the plan, write nothing
  --force            Allow changing an existing config to a different workspace
  --with-principles  Copy the optional starter principles/ set into the workspace
                     (copy-if-absent; existing files are never overwritten)
EOF
}
while [ $# -gt 0 ]; do
  case "$1" in
    --workspace) WORKSPACE="${2:-}"; shift 2 ;;
    --remote) REMOTE="${2:-}"; shift 2 ;;
    --target) TARGET="${2:-}"; shift 2 ;;
    --skills-dir) SKILLS_DIR="${2:-}"; shift 2 ;;
    --instructions) INSTRUCTIONS="${2:-}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --force) FORCE=1; shift ;;
    --with-principles) WITH_PRINCIPLES=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done
if [ -n "$WORKSPACE" ] && [ -n "$REMOTE" ]; then
  echo "pass only one of --workspace / --remote" >&2; exit 2
fi
if [ -z "$WORKSPACE" ] && [ -z "$REMOTE" ]; then
  echo "one of --workspace / --remote is required" >&2; usage >&2; exit 2
fi
MODE="local"; WS_TARGET="$WORKSPACE"
if [ -n "$REMOTE" ]; then
  MODE="remote"; WS_TARGET="$REMOTE"
  case "$REMOTE" in *@*:/*) : ;; *) echo "--remote must look like user@host:/absolute/path" >&2; exit 2 ;; esac
else
  [ -d "$WORKSPACE" ] || { echo "workspace not found: $WORKSPACE" >&2; exit 1; }
  WORKSPACE="$(cd "$WORKSPACE" && pwd)"; WS_TARGET="$WORKSPACE"
fi
mkdir -p "$TARGET" 2>/dev/null || true
[ -d "$TARGET" ] || { echo "target not found: $TARGET" >&2; exit 1; }
TARGET="$(cd "$TARGET" && pwd)"
[ -n "$SKILLS_DIR" ] || SKILLS_DIR="$TARGET/skills"
case "$SKILLS_DIR" in /*) : ;; *) SKILLS_DIR="$TARGET/$SKILLS_DIR" ;; esac
[ -n "$INSTRUCTIONS" ] || INSTRUCTIONS="AGENTS.md"
case "$INSTRUCTIONS" in /*) : ;; *) INSTRUCTIONS="$TARGET/$INSTRUCTIONS" ;; esac

CONFIG_DIR="$SKILLS_DIR/$REPO-generic"
CONFIG="$CONFIG_DIR/config.json"
BEGIN="<!-- BEGIN $REPO-generic-adapter -->"
END="<!-- END $REPO-generic-adapter -->"
SKILL_NAMES="neuron-tools retrieval-routing project-notes note-claim dinomem-debug synthesize-from-doc"

# Neuron extends dinomem base: warn (do not block) if no base adapter/config
# for this harness is visible next to where we install.
BASE_FOUND=0
for c in "$SKILLS_DIR/dinomem-generic/config.json" "$SKILLS_DIR/dinomem-muse/config.json" \
         "$SKILLS_DIR/dinomem/config.json" "$TARGET/.dinomem/config.json" \
         "$TARGET/.dinomem.toml" "$TARGET/dinomem.toml"; do
  [ -f "$c" ] && BASE_FOUND=1
done
if [ "$BASE_FOUND" != 1 ]; then
  echo "WARNING: no dinomem base adapter/config found for this harness." >&2
  echo "         Install the dinomem base adapter first (neuron extends base);" >&2
  echo "         continuing — wrapper skills will work once base is in place." >&2
fi

echo "$REPO generic adapter v$VERSION"
echo "  mode:         $MODE"
echo "  workspace:    $WS_TARGET"
echo "  target:       $TARGET"
for s in $SKILL_NAMES; do echo "  skill:        $SKILLS_DIR/$s/SKILL.md"; done
echo "  config:       $CONFIG"
echo "  instructions: $INSTRUCTIONS (marker-bounded block, backup first)"
echo "  schedules:    $CONFIG_DIR/schedules.md (doc only; no cron jobs created)"
[ "$WITH_PRINCIPLES" = 1 ] && echo "  principles:   starter set -> workspace principles/ (copy-if-absent)"
if [ "$DRY_RUN" = 1 ]; then echo "dry-run: nothing written"; exit 0; fi

if [ -f "$CONFIG" ] && [ "$FORCE" != 1 ]; then
  EXISTING="$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); print(c.get("mode",""), c.get("workspace",""))' "$CONFIG" 2>/dev/null || echo '? ?')"
  if [ "$EXISTING" != "$MODE $WS_TARGET" ]; then
    echo "existing config points at '$EXISTING'; re-run with --force to change it" >&2; exit 1
  fi
fi

mkdir -p "$SKILLS_DIR" "$CONFIG_DIR" "$(dirname "$INSTRUCTIONS")"
for s in $SKILL_NAMES; do
  mkdir -p "$SKILLS_DIR/$s"
  cp "$ADAPTER_DIR/skills/$s/SKILL.md" "$SKILLS_DIR/$s/SKILL.md"
done
cp "$ADAPTER_DIR/schedules.md" "$CONFIG_DIR/schedules.md"

# Optional starter principles: explicit opt-in, copy-if-absent into the
# workspace (the one adapter write into workspace data; user-owned after).
if [ "$WITH_PRINCIPLES" = 1 ]; then
  if [ "$MODE" = remote ]; then
    _phost="${WS_TARGET%%:*}"; _ppath="${WS_TARGET#*:}"
    # shellcheck disable=SC2086
    tar -cf - -C "$REPO_DIR" principles | ssh -o BatchMode=yes -o ConnectTimeout=15 ${DINOMEM_SSH_OPTS:-} "$_phost" "mkdir -p '$_ppath' && tar -xf - --skip-old-files -C '$_ppath'"
  else
    mkdir -p "$WORKSPACE/principles"
    for _pf in "$REPO_DIR/principles"/*.md; do
      _pdst="$WORKSPACE/principles/$(basename "$_pf")"
      [ -e "$_pdst" ] || cp "$_pf" "$_pdst"
    done
  fi
  echo "principles:   starter set in workspace principles/ (existing files kept)"
fi


MEMORY_SHA=""
if [ -f "$TARGET/MEMORY.md" ]; then
  MEMORY_SHA="$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$TARGET/MEMORY.md")"
fi
REPO="$REPO" VERSION="$VERSION" MODE="$MODE" WS_TARGET="$WS_TARGET" TARGET="$TARGET" \
SKILLS_DIR="$SKILLS_DIR" INSTRUCTIONS="$INSTRUCTIONS" MEMORY_SHA="$MEMORY_SHA" WITH_PRINCIPLES="$WITH_PRINCIPLES" \
python3 - "$CONFIG" <<'PY'
import json, os, sys
cfg = {
    "repo": os.environ["REPO"],
    "version": os.environ["VERSION"],
    "harness": "generic",
    "mode": os.environ["MODE"],
    "workspace": os.environ["WS_TARGET"],
    "target": os.environ["TARGET"],
    "skills_dir": os.environ["SKILLS_DIR"],
    "instructions_file": os.environ["INSTRUCTIONS"],
    "memory_md_sha256_at_install": os.environ["MEMORY_SHA"] or None,
    "principles": os.environ.get("WITH_PRINCIPLES") == "1",
}
path = sys.argv[1]
try:
    _old = json.load(open(path)) if os.path.exists(path) else {}
except Exception:
    _old = {}
if _old.get("principles") and _old.get("workspace") == cfg["workspace"]:
    cfg["principles"] = True
with open(sys.argv[1], "w") as f:
    json.dump(cfg, f, indent=2); f.write("\n")
PY

# Instruction-file block: replace existing block in place, never duplicate.
python3 - "$INSTRUCTIONS" "$BEGIN" "$END" "$ADAPTER_DIR/agents-block.md" "$CONFIG_DIR/agents-block.pending.md" <<'PY'
import os, shutil, sys, time
path, begin, end, template, pending = sys.argv[1:6]
block = begin + "\n" + open(template).read().rstrip() + "\n" + end + "\n"
old = open(path).read() if os.path.exists(path) else ""
if begin in old and end in old:
    pre, rest = old.split(begin, 1)
    _, post = rest.split(end, 1)
    new = pre + block + post.lstrip("\n")
else:
    new = old + ("\n" if old and not old.endswith("\n") else "") + ("\n" if old else "") + block
if new != old:
    if old:
        shutil.copyfile(path, path + ".bak." + time.strftime("%Y%m%dT%H%M%S"))
    try:
        with open(path, "w") as f:
            f.write(new)
    except OSError as e:
        with open(pending, "w") as f:
            f.write(block)
        print(f"WARNING: could not write {path} ({e}); append {pending} to it, then re-run verify")
        raise SystemExit(0)
    print("instruction block written (backup saved)" if old else "instruction file created with adapter block")
else:
    print("instruction block already current")
PY
echo "installed. Verify: bash adapters/generic/verify.sh --target \"$TARGET\""
