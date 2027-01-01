#!/usr/bin/env bash
# Shared implementation for dinomem-neuron harness adapters.
# Each adapters/<harness>/{install,verify,uninstall}.sh sets HARNESS, DISPLAY,
# HOME_FLAG/HOME_DEFAULT, SKILLS_TEMPLATE, INSTR_TEMPLATE (placeholders
# {target} {home} {skills}; optional *_USER variants for --user scope,
# INSTR_FRONTMATTER, EXTRA_COPIES, VERIFY_PY_TEMPLATE) and calls one of
# dinomem_adapter_install / _verify / _uninstall. Behavior mirrors the
# muse/generic adapters: idempotent, marker-bounded instruction block with
# backup first, config backup on change, MEMORY.md never written, no cron
# jobs created, workspace data never touched on uninstall (the one opt-in
# exception: --with-principles copies the starter principles/ set into the
# workspace, copy-if-absent; uninstall keeps it — user-owned once installed).
# shellcheck shell=bash

REPO="dinomem-neuron"
ADAPTER_DIR="$(cd "$(dirname "${BASH_SOURCE[1]:-$0}")" && pwd)"
REPO_DIR="$(cd "$ADAPTER_DIR/../.." && pwd)"
VERSION="$(cat "$REPO_DIR/VERSION" 2>/dev/null || echo unknown)"
SKILL_NAMES="neuron-tools retrieval-routing project-notes note-claim dinomem-debug synthesize-from-doc"

_expand() { # template -> path with {target}/{home}/{skills} substituted
  local p="$1"
  p="${p//\{target\}/$TARGET}"; p="${p//\{home\}/$HOME_DIR}"; p="${p//\{skills\}/$SKILLS_DIR}"
  printf '%s' "$p"
}

_parse() { # mode(install|verify|uninstall) args...
  MODE_ARG="$1"; shift
  WORKSPACE=""; REMOTE=""; TARGET="$PWD"; SKILLS_DIR=""; INSTRUCTIONS=""
  HOME_DIR="${HOME_DEFAULT:-$HOME}"; DRY_RUN=0; FORCE=0; USER_SCOPE=0; SKIP_REMOTE=0; WITH_PRINCIPLES=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --workspace) WORKSPACE="${2:-}"; shift 2 ;;
      --remote) REMOTE="${2:-}"; shift 2 ;;
      --target) TARGET="${2:-}"; shift 2 ;;
      --skills-dir) SKILLS_DIR="${2:-}"; shift 2 ;;
      --instructions) INSTRUCTIONS="${2:-}"; shift 2 ;;
      --dry-run) DRY_RUN=1; shift ;;
      --force) FORCE=1; shift ;;
      --user) USER_SCOPE=1; shift ;;
      --with-principles) WITH_PRINCIPLES=1; shift ;;
      --skip-remote-check) SKIP_REMOTE=1; shift ;;
      -h|--help) _usage; exit 0 ;;
      *)
        if [ -n "${HOME_FLAG:-}" ] && [ "$1" = "$HOME_FLAG" ]; then
          HOME_DIR="${2:-}"; shift 2
        else
          echo "unknown argument: $1" >&2; _usage >&2; exit 2
        fi ;;
    esac
  done
  # Resolve target/home to absolute paths (create target only on install).
  if [ "$MODE_ARG" = install ]; then mkdir -p "$TARGET" 2>/dev/null || true; fi
  [ -d "$TARGET" ] && TARGET="$(cd "$TARGET" && pwd)"
  case "$HOME_DIR" in /*) : ;; *) HOME_DIR="$TARGET/$HOME_DIR" ;; esac
  local skills_tmpl="$SKILLS_TEMPLATE" instr_tmpl="$INSTR_TEMPLATE"
  if [ "$USER_SCOPE" = 1 ]; then
    [ -n "${SKILLS_TEMPLATE_USER:-}" ] && skills_tmpl="$SKILLS_TEMPLATE_USER"
    [ -n "${INSTR_TEMPLATE_USER:-}" ] && instr_tmpl="$INSTR_TEMPLATE_USER"
  fi
  [ -n "$SKILLS_DIR" ] || SKILLS_DIR="$(_expand "$skills_tmpl")"
  case "$SKILLS_DIR" in /*) : ;; *) SKILLS_DIR="$TARGET/$SKILLS_DIR" ;; esac
  if [ -z "$INSTRUCTIONS" ] && [ "$MODE_ARG" != install ] && [ -f "$SKILLS_DIR/$REPO-$HARNESS/config.json" ]; then
    INSTRUCTIONS="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("instructions_file",""))' "$SKILLS_DIR/$REPO-$HARNESS/config.json" 2>/dev/null || true)"
  fi
  [ -n "$INSTRUCTIONS" ] || INSTRUCTIONS="$(_expand "$instr_tmpl")"
  case "$INSTRUCTIONS" in /*) : ;; *) INSTRUCTIONS="$TARGET/$INSTRUCTIONS" ;; esac
  CONFIG_DIR="$SKILLS_DIR/$REPO-$HARNESS"
  CONFIG="$CONFIG_DIR/config.json"
  BEGIN="<!-- BEGIN $REPO-$HARNESS-adapter -->"
  END="<!-- END $REPO-$HARNESS-adapter -->"
}

_usage() {
  cat <<EOF
Usage: bash adapters/$HARNESS/install.sh (--workspace PATH | --remote user@host:PATH)
         [--target DIR] [--skills-dir DIR] [--instructions FILE]${HOME_FLAG:+ [$HOME_FLAG DIR]} [--user] [--with-principles] [--dry-run] [--force]
       bash adapters/$HARNESS/verify.sh [--target DIR] [--skills-dir DIR] [--instructions FILE]${HOME_FLAG:+ [$HOME_FLAG DIR]} [--user] [--skip-remote-check]
       bash adapters/$HARNESS/uninstall.sh [--target DIR] [--skills-dir DIR] [--instructions FILE]${HOME_FLAG:+ [$HOME_FLAG DIR]} [--user] [--dry-run]

  --workspace PATH    Local dinomem-neuron workspace (directory containing memory/)
  --remote TARGET     SSH remote workspace, form user@host:/absolute/path
  --target DIR        Project directory (default: \$PWD)
  --skills-dir DIR    Override where wrapper skills are installed
  --instructions FILE Override instruction/rules file for the marker block
  --user              User/global scope instead of project scope (where supported)
  --dry-run           Print the plan, write/remove nothing
  --force             Allow changing an existing config to a different workspace
  --with-principles   Copy the optional starter principles/ set into the workspace
                      (copy-if-absent; existing files are never overwritten)
EOF
}

_install_principles() { # copy-if-absent starter principles into the workspace
  # Explicit opt-in (--with-principles) is the one adapter write into workspace
  # data; existing files are user-owned and never overwritten.
  if [ "$MODE_ARG" != install ] || [ "${WITH_PRINCIPLES:-0}" != 1 ]; then return 0; fi
  if [ -n "$REMOTE" ]; then
    local host="${REMOTE%%:*}" rpath="${REMOTE#*:}"
    # shellcheck disable=SC2086
    tar -cf - -C "$REPO_DIR" principles | ssh -o BatchMode=yes -o ConnectTimeout=15 ${DINOMEM_SSH_OPTS:-} "$host" "mkdir -p '$rpath' && tar -xf - --skip-old-files -C '$rpath'"
  else
    mkdir -p "$WORKSPACE/principles"
    local f dst
    for f in "$REPO_DIR/principles"/*.md; do
      dst="$WORKSPACE/principles/$(basename "$f")"
      [ -e "$dst" ] || cp "$f" "$dst"
    done
  fi
  echo "principles:   starter set in workspace principles/ (existing files kept)"
}

dinomem_adapter_install() {
  _parse install "$@"
  if [ -n "$WORKSPACE" ] && [ -n "$REMOTE" ]; then
    echo "pass only one of --workspace / --remote" >&2; exit 2
  fi
  if [ -z "$WORKSPACE" ] && [ -z "$REMOTE" ]; then
    echo "one of --workspace / --remote is required" >&2; _usage >&2; exit 2
  fi
  local mode="local" ws_target="$WORKSPACE"
  if [ -n "$REMOTE" ]; then
    mode="remote"; ws_target="$REMOTE"
    case "$REMOTE" in *@*:/*) : ;; *) echo "--remote must look like user@host:/absolute/path" >&2; exit 2 ;; esac
  else
    [ -d "$WORKSPACE" ] || { echo "workspace not found: $WORKSPACE" >&2; exit 1; }
    WORKSPACE="$(cd "$WORKSPACE" && pwd)"; ws_target="$WORKSPACE"
  fi
  [ -d "$TARGET" ] || { echo "target not found: $TARGET" >&2; exit 1; }

  # Neuron extends dinomem base: warn (do not block) if no base adapter/config
  # for this harness is visible next to where we install.
  local base_found=0 c
  for c in "$SKILLS_DIR/dinomem-$HARNESS/config.json" "$SKILLS_DIR/dinomem-generic/config.json" \
           "$SKILLS_DIR/dinomem-muse/config.json" "$SKILLS_DIR/dinomem/config.json" \
           "$TARGET/.dinomem/config.json" "$TARGET/.dinomem.toml" "$TARGET/dinomem.toml"; do
    [ -f "$c" ] && base_found=1
  done
  if [ "$base_found" != 1 ]; then
    echo "WARNING: no dinomem base adapter/config found for $DISPLAY." >&2
    echo "         Install the dinomem base adapter first (neuron extends base);" >&2
    echo "         continuing — wrapper skills will work once base is in place." >&2
  fi

  echo "$REPO $DISPLAY adapter v$VERSION"
  echo "  mode:         $mode"
  echo "  workspace:    $ws_target"
  echo "  target:       $TARGET"
  local s
  for s in $SKILL_NAMES; do echo "  skill:        $SKILLS_DIR/$s/SKILL.md"; done
  echo "  config:       $CONFIG"
  echo "  instructions: $INSTRUCTIONS (marker-bounded block, backup first)"
  echo "  schedules:    $CONFIG_DIR/schedules.md (doc only; no cron jobs created)"
  [ "$WITH_PRINCIPLES" = 1 ] && echo "  principles:   starter set -> workspace principles/ (copy-if-absent)"
  local pair src dst
  for pair in ${EXTRA_COPIES:-}; do
    src="${pair%%:*}"; dst="$(_expand "${pair#*:}")"
    echo "  extra:        $dst"
  done
  if [ "$DRY_RUN" = 1 ]; then echo "dry-run: nothing written"; return 0; fi

  if [ -f "$CONFIG" ] && [ "$FORCE" != 1 ]; then
    local existing
    existing="$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); print(c.get("mode",""), c.get("workspace",""))' "$CONFIG" 2>/dev/null || echo '? ?')"
    if [ "$existing" != "$mode $ws_target" ]; then
      echo "existing config points at '$existing'; re-run with --force to change it" >&2; exit 1
    fi
  fi

  mkdir -p "$SKILLS_DIR" "$CONFIG_DIR" "$(dirname "$INSTRUCTIONS")"
  for s in $SKILL_NAMES; do
    mkdir -p "$SKILLS_DIR/$s"
    cp "$ADAPTER_DIR/skills/$s/SKILL.md" "$SKILLS_DIR/$s/SKILL.md"
  done
  cp "$ADAPTER_DIR/schedules.md" "$CONFIG_DIR/schedules.md"
  _install_principles
  for pair in ${EXTRA_COPIES:-}; do
    src="${pair%%:*}"; dst="$(_expand "${pair#*:}")"
    mkdir -p "$(dirname "$dst")"
    if [ -f "$dst" ] && ! cmp -s "$ADAPTER_DIR/$src" "$dst"; then
      cp "$dst" "$dst.bak.$(date +%Y%m%dT%H%M%S)"
      echo "backed up existing $dst"
    fi
    cp "$ADAPTER_DIR/$src" "$dst"
  done

  local memory_sha=""
  if [ -f "$TARGET/MEMORY.md" ]; then
    memory_sha="$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$TARGET/MEMORY.md")"
  fi
  REPO="$REPO" VERSION="$VERSION" HARNESS="$HARNESS" MODE="$mode" WS_TARGET="$ws_target" WITH_PRINCIPLES="$WITH_PRINCIPLES" \
  TARGET="$TARGET" SKILLS_DIR="$SKILLS_DIR" INSTRUCTIONS="$INSTRUCTIONS" MEMORY_SHA="$memory_sha" \
  python3 - "$CONFIG" <<'PY'
import json, os, shutil, sys, time
cfg = {
    "repo": os.environ["REPO"],
    "version": os.environ["VERSION"],
    "harness": os.environ["HARNESS"],
    "mode": os.environ["MODE"],
    "workspace": os.environ["WS_TARGET"],
    "target": os.environ["TARGET"],
    "skills_dir": os.environ["SKILLS_DIR"],
    "instructions_file": os.environ["INSTRUCTIONS"],
    "memory_md_sha256_at_install": os.environ["MEMORY_SHA"] or None,
    "principles": os.environ.get("WITH_PRINCIPLES") == "1",
}
try:
    _old = json.load(open(path)) if os.path.exists(path) else {}
except Exception:
    _old = {}
if _old.get("principles") and _old.get("workspace") == cfg["workspace"]:
    cfg["principles"] = True
new = json.dumps(cfg, indent=2) + "\n"
path = sys.argv[1]
old = open(path).read() if os.path.exists(path) else ""
if old and old != new:
    shutil.copyfile(path, path + ".bak." + time.strftime("%Y%m%dT%H%M%S"))
    print("config backed up before update")
with open(path, "w") as f:
    f.write(new)
PY

  # Instruction/rules block: replace existing block in place, never duplicate;
  # back up the file before first modification. INSTR_FRONTMATTER (Cursor
  # .mdc) is prepended when the file has no frontmatter yet.
  INSTR_FRONTMATTER="${INSTR_FRONTMATTER:-}" \
  python3 - "$INSTRUCTIONS" "$BEGIN" "$END" "$ADAPTER_DIR/agents-block.md" "$CONFIG_DIR/agents-block.pending.md" <<'PY'
import os, shutil, sys, time
path, begin, end, template, pending = sys.argv[1:6]
frontmatter = os.environ.get("INSTR_FRONTMATTER", "")
block = begin + "\n" + open(template).read().rstrip() + "\n" + end + "\n"
old = open(path).read() if os.path.exists(path) else ""
if begin in old and end in old:
    pre, rest = old.split(begin, 1)
    _, post = rest.split(end, 1)
    new = pre + block + post.lstrip("\n")
else:
    new = old + ("\n" if old and not old.endswith("\n") else "") + ("\n" if old else "") + block
if frontmatter and path.endswith(".mdc") and not new.startswith("---\n"):
    new = frontmatter + new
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
  echo "installed. Verify: bash adapters/$HARNESS/verify.sh --target \"$TARGET\""
}

dinomem_adapter_verify() {
  _parse verify "$@"
  local fail=0 s
  _pass() { echo "PASS $1"; }
  _fail() { echo "FAIL $1"; fail=1; }
  for s in $SKILL_NAMES; do
    [ -f "$SKILLS_DIR/$s/SKILL.md" ] && _pass "skill $s installed" || _fail "skill $s missing"
  done
  [ -f "$CONFIG_DIR/schedules.md" ] && _pass "schedules doc present" || _fail "schedules doc missing"
  local pair src dst
  for pair in ${EXTRA_COPIES:-}; do
    src="${pair%%:*}"; dst="$(_expand "${pair#*:}")"
    [ -f "$dst" ] && _pass "extra file $src present" || _fail "extra file $src missing: $dst"
  done
  if [ -n "${VERIFY_PY_TEMPLATE:-}" ]; then
    local py="$(_expand "$VERIFY_PY_TEMPLATE")"
    if [ -f "$py" ] && python3 -c 'import sys; compile(open(sys.argv[1]).read(), sys.argv[1], "exec")' "$py" 2>/dev/null; then
      _pass "python module compiles: $py"
    else
      _fail "python module missing or does not compile: $py"
    fi
  fi
  local mode="" ws_target="" mem_sha="" princ=""
  if [ -f "$CONFIG" ]; then
    if read -r mode ws_target mem_sha princ <<EOF
$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); print(c.get("mode",""), c.get("workspace",""), c.get("memory_md_sha256_at_install") or "-", "1" if c.get("principles") else "0")' "$CONFIG" 2>/dev/null)
EOF
    then _pass "config valid ($mode $ws_target)"; else _fail "config unreadable"; fi
  else
    _fail "config missing: $CONFIG"
  fi
  if [ -f "$INSTRUCTIONS" ]; then
    local n
    n="$(grep -c -F "$BEGIN" "$INSTRUCTIONS" || true)"
    [ "$n" = 1 ] && _pass "instruction block present exactly once" || _fail "instruction block count=$n"
    case "$INSTRUCTIONS" in *.mdc) if [ -n "${INSTR_FRONTMATTER:-}" ]; then
      grep -q '^alwaysApply: true' "$INSTRUCTIONS" && _pass "rule frontmatter alwaysApply: true" || _fail "rule frontmatter missing alwaysApply: true"
    fi ;; esac
  else
    _fail "instruction file missing: $INSTRUCTIONS"
  fi
  if [ "$mode" = local ] && [ -n "$ws_target" ]; then
    [ -d "$ws_target" ] && _pass "local workspace reachable" || _fail "local workspace missing: $ws_target"
    if [ "$princ" = 1 ]; then
      [ -f "$ws_target/principles/INDEX.md" ] && _pass "principles/INDEX.md present" || _fail "principles/INDEX.md missing in workspace"
    fi
  elif [ "$mode" = remote ] && [ -n "$ws_target" ]; then
    if [ "$SKIP_REMOTE" = 1 ]; then
      echo "SKIP remote workspace check"
    else
      local host="${ws_target%%:*}" rpath="${ws_target#*:}"
      # shellcheck disable=SC2086
      if ssh -o BatchMode=yes -o ConnectTimeout=10 ${DINOMEM_SSH_OPTS:-} "$host" "test -d '$rpath'" 2>/dev/null; then
        _pass "remote workspace reachable"
        if [ "$princ" = 1 ]; then
          # shellcheck disable=SC2086
          ssh -o BatchMode=yes -o ConnectTimeout=10 ${DINOMEM_SSH_OPTS:-} "$host" "test -f '$rpath/principles/INDEX.md'" 2>/dev/null \
            && _pass "principles/INDEX.md present" || _fail "principles/INDEX.md missing in workspace"
        fi
      else
        _fail "remote workspace unreachable: $ws_target"
      fi
    fi
  fi
  if [ -n "$mem_sha" ] && [ "$mem_sha" != "-" ] && [ -f "$TARGET/MEMORY.md" ]; then
    local now
    now="$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$TARGET/MEMORY.md")"
    [ "$now" = "$mem_sha" ] && _pass "MEMORY.md unchanged since install" || echo "NOTE MEMORY.md changed since install (adapter never writes it; likely normal memory upkeep)"
  fi
  [ "$fail" = 0 ] && echo "VERIFY: OK" || echo "VERIFY: FAILED"
  return "$fail"
}

dinomem_adapter_uninstall() {
  _parse uninstall "$@"
  local s pair src dst
  for s in $SKILL_NAMES "$REPO-$HARNESS"; do
    echo "remove $SKILLS_DIR/$s"
    [ "$DRY_RUN" = 1 ] || rm -rf "${SKILLS_DIR:?}/$s"
  done
  for pair in ${EXTRA_COPIES:-}; do
    src="${pair%%:*}"; dst="$(_expand "${pair#*:}")"
    echo "remove $dst"
    [ "$DRY_RUN" = 1 ] || rm -f "$dst"
  done
  echo "strip adapter block from $INSTRUCTIONS"
  if [ "$DRY_RUN" != 1 ] && [ -f "$INSTRUCTIONS" ]; then
    python3 - "$INSTRUCTIONS" "$BEGIN" "$END" <<'PY'
import os, re, sys
path, begin, end = sys.argv[1:4]
text = open(path).read()
if begin in text and end in text:
    pre, rest = text.split(begin, 1)
    _, post = rest.split(end, 1)
    new = (pre.rstrip() + "\n" + post.lstrip("\n")) if pre.strip() else post.lstrip("\n")
    # Remove the file entirely if only our frontmatter / whitespace remains.
    stripped = re.sub(r"\A---\n.*?\n---\n?", "", new, flags=re.S).strip()
    if not stripped:
        os.remove(path)
    else:
        with open(path, "w") as f:
            f.write(new)
PY
  fi
  echo "workspace principles/ (if installed) kept — user-owned"
  [ "$DRY_RUN" = 1 ] && echo "dry-run: nothing removed" || echo "uninstalled (workspace data and MEMORY.md untouched)"
}
