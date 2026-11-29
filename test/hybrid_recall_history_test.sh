#!/usr/bin/env bash
# hybrid_recall_history_test.sh — pins the HISTORY intent + git_history leg.  [v1]
#
# WHY: recall for "how did X work before / when was X deleted" used to fan out to
# legs that only see TODAY's files and memory, so a deleted file looked like it
# never existed (measured 2026-11-29). Contract: history phrasing (EN + ID)
# routes to the git_history leg; ordinary recall does NOT; the leg returns the
# deleted-at sha from the snapshot store; it fails SOFT ([]) when base's
# procedures/git_history.py CLI is absent (older base install).
# Needs base's git_history.py: DINOMEM_BASE_REPO (default ../dinomem sibling).
set -uo pipefail 2>/dev/null || true
HERE="$(cd "$(dirname "$0")" && pwd)"
HR="$HERE/../tools/hybrid_recall.py"
BASE="${DINOMEM_BASE_REPO:-$HERE/../../dinomem}"
GH="$BASE/procedures/git_history.py"
[ -f "$GH" ] || { echo "SKIP: base git_history.py not found at $GH (set DINOMEM_BASE_REPO)"; exit 0; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
W="$TMP/ws"; mkdir -p "$W/procedures" "$W/lib"
cp "$GH" "$W/procedures/"
s() { git --git-dir="$W/.dinomem-snap.git" --work-tree="$W" "$@"; }
s init -q
echo 'export function redactProse(){}' > "$W/lib/preview.ts"; s add lib; s commit -q -m t1
rm "$W/lib/preview.ts"; s add -A lib; s commit -q -m t2
DEL=$(s log -1 --format=%h)
DINOMEM_WORKSPACE="$W" HR="$HR" DEL="$DEL" python3 - <<'EOF'
import importlib.util, os, sys
spec = importlib.util.spec_from_file_location("hr", os.environ["HR"])
hr = importlib.util.module_from_spec(spec); spec.loader.exec_module(hr)
fail = 0
def ck(label, ok):
    global fail
    print(("  ok   " if ok else "  FAIL ") + label); fail += (not ok)
H = hr.INTENTS["history"]
for q in ["how did the old version of preview.ts work", "when was preview.ts deleted",
          "versi lama censor gimana", "kapan dihapus file preview", "sejak kapan ini rusak",
          "what did the original implementation look like", "it used to work before"]:
    ck(f"history: {q!r}", hr.classify(q, None) == H)
for q in ["what did we decide about pricing", "since we decided on the plan, what next",
          "dulu kita sepakat apa", "what calls diff_since"]:
    ck(f"NOT history: {q!r}", hr.classify(q, None) != H)
ck("hint 'history' accepted", hr.classify("x", "history") == H)
r = hr.leg_git_history("when was preview.ts deleted", 5)
ck("leg finds deleted file with deleted-at sha",
   bool(r) and "DELETED" in r[0]["content"] and os.environ["DEL"] in r[0]["content"])
r = hr.leg_git_history("when did redactProse disappear", 5)
ck("leg pickaxe on identifier", any("removed from lib/preview.ts" in c["content"] for c in r))
ck("leg no token -> []", hr.leg_git_history("how did it work before", 5) == [])
os.remove(os.path.join(os.environ["DINOMEM_WORKSPACE"], "procedures", "git_history.py"))
ck("leg fail-soft without base CLI", hr.leg_git_history("when was preview.ts deleted", 5) == [])
print(f"hybrid_recall_history_test: {'FAIL' if fail else 'PASS'} ({fail} failed)")
sys.exit(1 if fail else 0)
EOF
