# Adapters — choose your harness

dinomem-neuron core is harness-agnostic (see [docs/HARNESS.md](../docs/HARNESS.md),
which extends the dinomem base harness spec). An adapter wires a specific
agent harness to an existing dinomem-neuron workspace. Install the dinomem
**base** adapter for your harness first — neuron extends base.

| Tier | Harness | Adapter | Install |
|---|---|---|---|
| 1 — tested | OpenClaw | built into `scripts/install.sh` (no flag) | `bash scripts/install.sh --workspace ~/.openclaw/workspace-myagent --agent-id myagent` |
| 1 — tested | Muse | [`muse/`](muse/README.md) | `bash scripts/install.sh --harness muse --remote user@host:/path/to/workspace` |
| 2 — generic | Claude Code, Codex, Hermes, Cursor-class, any shell-capable agent | [`generic/`](generic/README.md) | `bash scripts/install.sh --harness generic --remote user@host:/path/to/workspace --target .` |
| 3 — spec-only | anything else | write one against [docs/HARNESS.md](../docs/HARNESS.md) | — |

Tier 2 means supported *via* the generic adapter (neutral wrapper skills +
instruction-file block); those harnesses are not individually certified.
`--harness auto` detects OpenClaw vs Muse and fails closed on ambiguity;
generic is never auto-selected. No `--harness` flag keeps the original
OpenClaw install, unchanged.

## Writing an adapter — checklist

- [ ] Start from `generic/`; keep the layout (`install.sh`, `verify.sh`,
      `uninstall.sh`, `README.md`, `agents-block.md`, `schedules.md`,
      `skills/`).
- [ ] Declare the capability contract: workspace local|SSH-remote,
      instruction file, skills dir, session source, host scheduler
      (crontab/systemd on the workspace host, never ephemeral timers),
      native memory search, lifecycle hooks, config rules,
      owner/non-owner lanes.
- [ ] Flags: `--workspace|--remote`, `--dry-run`, `--force`; idempotent;
      marker-bounded instruction block with backup first.
- [ ] Never rewrite `MEMORY.md` unless your harness owns it as generated
      output.
- [ ] Warn if the dinomem base adapter/config for the harness is missing.
- [ ] Corpus/session search owner-only in every skill; generic source
      categories for non-owner audiences.
- [ ] Schedules documented, not created; single-operator cutover
      (shadow-run, then disable the old lane).
- [ ] Temp-dir test: dry-run, install, verify, idempotent, MEMORY.md
      untouched, uninstall, dispatch.
