#!/usr/bin/env bash
# dinomem-neuron Muse adapter installer.
# Installs Muse wrapper skills + config + an AGENTS.md block that point at an
# existing dinomem-neuron workspace (local path or SSH remote). It does NOT install
# Docker/TEI, patch OpenClaw config, register crons, or touch MEMORY.md.
# Idempotent: safe to re-run.
set -euo pipefail

REPO="dinomem-neuron"
ADAPTER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$ADAPTER_DIR/../.." && pwd)"
VERSION="$(cat "$REPO_DIR/VERSION" 2>/dev/null || echo unknown)"
WORKSPACE=""; REMOTE=""; MUSE_HOME="${MUSE_HOME:-$HOME}"; DRY_RUN=0; FORCE=0; WITH_PRINCIPLES=0

usage() {
  cat <<EOF
Usage: bash adapters/muse/install.sh (--workspace PATH | --remote user@host:PATH)
         [--muse-home DIR] [--with-principles] [--dry-run] [--force]

  --workspace PATH   Local dinomem-neuron workspace (the directory containing memory/)
  --remote TARGET    SSH remote workspace, form user@host:/absolute/path
  --muse-home DIR    Muse home (default: \$MUSE_HOME or \$HOME)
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
    --muse-home) MUSE_HOME="${2:-}"; shift 2 ;;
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
MODE="local"; TARGET="$WORKSPACE"
if [ -n "$REMOTE" ]; then
  MODE="remote"; TARGET="$REMOTE"
  case "$REMOTE" in *@*:/*) : ;; *) echo "--remote must look like user@host:/absolute/path" >&2; exit 2 ;; esac
else
  [ -d "$WORKSPACE" ] || { echo "workspace not found: $WORKSPACE" >&2; exit 1; }
  WORKSPACE="$(cd "$WORKSPACE" && pwd)"; TARGET="$WORKSPACE"
fi

SKILLS_DEST="$MUSE_HOME/workspace/custom-skills"
CONFIG_DIR="$SKILLS_DEST/$REPO-muse"
CONFIG="$CONFIG_DIR/config.json"
AGENTS="$MUSE_HOME/AGENTS.md"
BEGIN="<!-- BEGIN $REPO-muse-adapter -->"
END="<!-- END $REPO-muse-adapter -->"
SKILL_NAMES="neuron-tools retrieval-routing project-notes note-claim dinomem-debug synthesize-from-doc"

echo "$REPO Muse adapter v$VERSION"
echo "  mode:      $MODE"
echo "  workspace: $TARGET"
echo "  muse-home: $MUSE_HOME"
for s in $SKILL_NAMES; do echo "  skill:     $SKILLS_DEST/$s/SKILL.md"; done
echo "  config:    $CONFIG"
echo "  agents:    $AGENTS (marker-bounded block, backup first)"
echo "  schedules: $CONFIG_DIR/schedules.md (doc only; no cron jobs created)"
[ "$WITH_PRINCIPLES" = 1 ] && echo "  principles: starter set -> workspace principles/ (copy-if-absent)"
if [ "$DRY_RUN" = 1 ]; then echo "dry-run: nothing written"; exit 0; fi

if [ -f "$CONFIG" ] && [ "$FORCE" != 1 ]; then
  EXISTING="$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); print(c.get("mode",""), c.get("workspace",""))' "$CONFIG" 2>/dev/null || echo '? ?')"
  if [ "$EXISTING" != "$MODE $TARGET" ]; then
    echo "existing config points at '$EXISTING'; re-run with --force to change it" >&2; exit 1
  fi
fi

mkdir -p "$SKILLS_DEST" "$CONFIG_DIR"
for s in $SKILL_NAMES; do
  mkdir -p "$SKILLS_DEST/$s"
  cp "$ADAPTER_DIR/skills/$s/SKILL.md" "$SKILLS_DEST/$s/SKILL.md"
done
cp "$ADAPTER_DIR/schedules.md" "$CONFIG_DIR/schedules.md"

# Optional starter principles: explicit opt-in, copy-if-absent into the
# workspace (the one adapter write into workspace data; user-owned after).
if [ "$WITH_PRINCIPLES" = 1 ]; then
  if [ "$MODE" = remote ]; then
    _phost="${TARGET%%:*}"; _ppath="${TARGET#*:}"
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
if [ -f "$MUSE_HOME/MEMORY.md" ]; then
  MEMORY_SHA="$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$MUSE_HOME/MEMORY.md")"
fi
REPO="$REPO" VERSION="$VERSION" MODE="$MODE" TARGET="$TARGET" MEMORY_SHA="$MEMORY_SHA" WITH_PRINCIPLES="$WITH_PRINCIPLES" \
python3 - "$CONFIG" <<'PY'
import json, os, sys
cfg = {
    "repo": os.environ["REPO"],
    "version": os.environ["VERSION"],
    "harness": "muse",
    "mode": os.environ["MODE"],
    "workspace": os.environ["TARGET"],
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

# AGENTS.md block: replace existing block in place, never duplicate.
python3 - "$AGENTS" "$BEGIN" "$END" "$ADAPTER_DIR/agents-block.md" "$CONFIG_DIR/agents-block.pending.md" <<'PY'
import os, shutil, sys, time
agents, begin, end, template, pending = sys.argv[1:6]
block = begin + "\n" + open(template).read().rstrip() + "\n" + end + "\n"
old = open(agents).read() if os.path.exists(agents) else ""
if begin in old and end in old:
    pre, rest = old.split(begin, 1)
    _, post = rest.split(end, 1)
    new = pre + block + post.lstrip("\n")
else:
    new = old + ("\n" if old and not old.endswith("\n") else "") + ("\n" if old else "") + block
if new != old:
    if old:
        shutil.copyfile(agents, agents + ".bak." + time.strftime("%Y%m%dT%H%M%S"))
    try:
        with open(agents, "w") as f:
            f.write(new)
    except OSError as e:
        # Some harnesses protect AGENTS.md from script writes; hand the block
        # to the agent/user to append with file tools instead of half-failing.
        with open(pending, "w") as f:
            f.write(block)
        print(f"WARNING: could not write {agents} ({e}); append {pending} to it, then re-run verify")
        raise SystemExit(0)
    print("AGENTS.md block written (backup saved)" if old else "AGENTS.md created with adapter block")
else:
    print("AGENTS.md block already current")
PY
echo "installed. Verify: bash adapters/muse/verify.sh --muse-home \"$MUSE_HOME\""
