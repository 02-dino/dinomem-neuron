#!/usr/bin/env bash
# cron_fn_parity_test.sh — ANTI-DRIFT guard for upsert_cron.
#
# upsert_cron is hand-maintained in TWO installers: dinomem base
# (scripts/install.sh) and dinomem-neuron (scripts/install.sh). They must stay
# EXACTLY identical or a one-sided edit silently reintroduces a cron bug
# (duplicate-on-upgrade, foreign-line adoption, empty-crontab wipe) in only
# one layer. This test extracts both function bodies and asserts byte
# equality. The canonical copy is dinomem base; port it verbatim to neuron.
#
# If this fails: you edited one copy and not the other. Port the change.
#
# Locating the sibling: env DINOMEM_BASE_INSTALL overrides; else try common paths.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NEURON_SH="$HERE/../scripts/install.sh"

find_sibling() {
  [ -n "${DINOMEM_BASE_INSTALL:-}" ] && { echo "$DINOMEM_BASE_INSTALL"; return; }
  local c
  for c in \
    "$HERE/../../dinomem/scripts/install.sh" \
    "$HERE/../../../dinomem/scripts/install.sh" \
    "$HERE/../../github/dinomem/scripts/install.sh" \
    /root/.openclaw/workspace-analyst/github/dinomem/scripts/install.sh ; do
    [ -f "$c" ] && { echo "$c"; return; }
  done
  echo ""
}
BASE_SH="$(find_sibling)"

extract(){ awk '/^upsert_cron\(\) \{/{f=1} f{print} f&&/^}$/{exit}' "$1"; }

fail=0
[ -f "$NEURON_SH" ] || { echo "SKIP: neuron install.sh not found ($NEURON_SH)"; exit 0; }
if [ -z "$BASE_SH" ] || [ ! -f "$BASE_SH" ]; then
  echo "SKIP: base install.sh not found (set DINOMEM_BASE_INSTALL to enable parity check)"; exit 0
fi

# Both must actually contain the fix (guards against 'both reverted' passing trivially)
for f in "$BASE_SH" "$NEURON_SH"; do
  n=$(extract "$f" | grep -cE 'dinomem-managed|dino_sig'); [ "${n:-0}" -ge 2 ] || { echo "FAIL: $f upsert_cron missing tag/adoption logic"; fail=1; }
done

if diff <(extract "$BASE_SH") <(extract "$NEURON_SH") >/dev/null; then
  echo "ok: upsert_cron IDENTICAL across base + neuron (no drift)"
else
  echo "FAIL: upsert_cron DRIFTED between base and neuron:"
  diff <(extract "$BASE_SH") <(extract "$NEURON_SH") | sed 's/^/    /'
  fail=1
fi

echo "cron_fn_parity_test: $([ "$fail" = 0 ] && echo PASS || echo FAIL)"
exit "$fail"
