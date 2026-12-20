# shellcheck shell=bash
# retire_tools_md.sh — remove an installer-owned managed block from TOOLS.md.
#
# WHY THIS EXISTS (2026-12-20): OpenClaw retired TOOLS.md (docs/reference/
# templates/TOOLS.md: "Skills continue to define how tools work"; `doctor --fix`
# archives the file and merges custom content into AGENTS.md). dinomem / neuron /
# dinotrust used to inject their tool specs there. The spec now ships as a SKILL
# (HOW) and AGENTS.md keeps the one-line trigger (WHEN). An upgrade must therefore
# take OUR block back out, or the old spec keeps loading every turn next to the
# skill and the two drift.
#
# CONTRACT: only the span between BEGIN..END is touched. Anything else in
# TOOLS.md is the operator's and stays. If what remains is blank, the file is
# removed (an empty TOOLS.md still costs a bootstrap slot). A block that was
# hand-edited since install (block_guard sidecar mismatch) is copied to
# TOOLS.md.retired-<tag>-<ts> before removal, so no edit is lost silently.
# Idempotent: no file / no block -> no-op.
#
# USAGE: retire_tools_md_block <ws> <begin> <end> <guard_tag>
#   Needs ok/warn/plan helpers + DRY_RUN from the caller (both installers have them).
retire_tools_md_block() {
  local _ws="$1" _b="$2" _e="$3" _tag="$4" _f _side _tmp _ts
  _f="$_ws/TOOLS.md"
  [ -f "$_f" ] || return 0
  grep -qF "$_b" "$_f" 2>/dev/null || grep -qF "$_e" "$_f" 2>/dev/null || return 0
  if [ "${DRY_RUN:-0}" = 1 ]; then
    plan "remove retired $_tag block from TOOLS.md (spec now ships as a skill)"
    return 0
  fi
  _side="$_ws/.TOOLS.md.$_tag.blockhash"
  if declare -f block_guard_check >/dev/null 2>&1 \
     && ! block_guard_check "$_f" "$_b" "$_e" "$_tag" 0; then
    _ts="$(date +%Y%m%d-%H%M%S)"
    awk -v b="$_b" -v e="$_e" 'index($0,b){p=1} p{print} index($0,e){p=0}' "$_f" \
      > "$_f.retired-$_tag-$_ts"
    warn "TOOLS.md $_tag block was hand-edited — saved to $(basename "$_f").retired-$_tag-$_ts before removal; merge anything still needed into AGENTS.md or a skill."
  fi
  _tmp="$(mktemp)"
  # Strip BEGIN..END inclusive. An orphan marker (no partner) is dropped as a
  # single line only, so a broken block can never swallow the operator's content.
  awk -v b="$_b" -v e="$_e" '
    index($0,b){buf=$0; n=1; inblk=1; next}
    inblk && index($0,e){inblk=0; buf=""; n=0; next}
    inblk{buf=buf "\n" $0; n++; next}
    index($0,e){next}
    {print}
    END{ if(inblk){ sub(/^[^\n]*\n?/,"",buf); if(buf!="") print buf } }
  ' "$_f" > "$_tmp"
  if [ -z "$(tr -d '[:space:]' < "$_tmp")" ]; then
    rm -f "$_tmp" "$_f"
    ok "TOOLS.md: $_tag block removed; file was otherwise empty -> deleted (OpenClaw retired TOOLS.md)"
  else
    # collapse runs of >2 blank lines left behind by the cut
    awk 'NF{blank=0; print; next} {blank++; if(blank<=1) print}' "$_tmp" > "$_tmp.2" \
      && mv -f "$_tmp.2" "$_f"
    rm -f "$_tmp"
    ok "TOOLS.md: $_tag block removed (operator content kept)"
  fi
  rm -f "$_side"
}
