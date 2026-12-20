#!/usr/bin/env bash
# stock_hashes_test.sh -- block_guard accepts a block equal to a RELEASED stock body
# even when its sidecar is stale, and still refuses a real hand edit.
# Regression for 2026-12-20 (ads lane): stock v1.36.0 neuron block, sidecar from
# v1.35 -> guard refused, new trigger line never landed.
set -u
R="$(cd "$(dirname "$0")/.." && pwd)"
TAG="$(basename "$R")"
. "$R/lib/block_guard.sh"
pass=0; failn=0
t() { if eval "$2"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; failn=$((failn+1)); fi; }

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
B='<!-- BEGIN:x -->'; E='<!-- END:x -->'
printf 'top\n%s\nstock body\n%s\n' "$B" "$E" > "$T/A.md"
stock="$(printf '%s\nstock body\n%s\n' "$B" "$E" | _bg_sha)"
mkdir -p "$T/sh"; printf '# gen\n%s  v9.9.9 BLOCK\n' "$stock" > "$T/sh/$TAG.sha256"
echo 0000stale > "$T/.A.md.$TAG.blockhash"

export BLOCK_GUARD_STOCK_DIR="$T/sh"
t "stale sidecar + stock body -> allowed" 'block_guard_check "$T/A.md" "$B" "$E" "$TAG" 0'
printf 'top\n%s\nstock body\nmy edit\n%s\n' "$B" "$E" > "$T/A.md"
t "stale sidecar + hand edit -> refused" '! block_guard_check "$T/A.md" "$B" "$E" "$TAG" 0'
echo PROTECTED > "$T/.A.md.$TAG.blockhash"
printf 'top\n%s\nstock body\n%s\n' "$B" "$E" > "$T/A.md"
t "PROTECTED pin wins over stock match" '! block_guard_check "$T/A.md" "$B" "$E" "$TAG" 0'
echo 0000stale > "$T/.A.md.$TAG.blockhash"
export BLOCK_GUARD_STOCK_DIR="$T/none"
t "no stock list -> old behaviour (refuse)" '! block_guard_check "$T/A.md" "$B" "$E" "$TAG" 0'
unset BLOCK_GUARD_STOCK_DIR
t "shipped list resolves from lib dir" '[ -f "$_BG_LIB_DIR/../stock_hashes/$TAG.sha256" ]'
t "current install.sh bodies are listed" 'python3 "$R/scripts/gen_stock_hashes.py" --tag "$TAG" --check >/dev/null'

echo "passed=$pass failed=$failn"
[ "$failn" -eq 0 ]
