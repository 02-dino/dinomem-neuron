# Contributing to dinomem-neuron

## Harnesses: every one first-class

dinomem-neuron is harness-agnostic and **every harness is first-class
natively** — OpenClaw, Muse, Claude Code, Codex (OpenAI), Cursor, Hermes,
and the OpenAI Agents SDK each have a native adapter in `adapters/`,
ChatGPT is a documented remote API/MCP surface (`adapters/chatgpt/`), and
any other shell-capable agent uses `adapters/generic/`. There are no
support tiers. The capability matrix and adapter contract live in
[docs/HARNESS.md](docs/HARNESS.md); keep it, the README matrix, and
[adapters/README.md](adapters/README.md) in sync when you touch an adapter,
and state verification honestly (live-tested vs installer-tested vs
documented).

## Adding or changing an adapter

Follow the checklist in [adapters/README.md](adapters/README.md). In short:
native instruction surface + skills location for that harness, consistent
flags (`--workspace|--remote`, `--target`, `--skills-dir`,
`--instructions`, `--dry-run`, `--force`), idempotent install with
marker-bounded block + backups (instruction file and config), MEMORY.md
never rewritten, corpus/session search owner-only in every skill, schedules
documented (host-side) never created, and temp-dir tests.

Native adapters share `adapters/_common.sh`; muse/generic keep standalone
scripts with the same conventions. Dispatch lives at the top of
`scripts/install.sh` / `scripts/uninstall.sh`: no `--harness` flag must keep
meaning the original OpenClaw path, `--harness auto` must fail closed unless
exactly one harness is detected, and generic / openai-agents-sdk / chatgpt
must never be auto-selected.

## Tests

```bash
bash test/harness_adapters_test.sh   # claude-code, codex, cursor, hermes,
                                     # openai-agents-sdk, dispatch, auto
bash test/muse_adapter_test.sh
bash test/generic_adapter_test.sh
```

Adapter tests are fully sandboxed in `mktemp` dirs — no network, no real
home directory, no workspace data. New adapters need equivalent coverage:
dry-run writes nothing, install, verify, idempotent re-install (block
exactly once), MEMORY.md untouched, config change requires `--force`,
uninstall (incl. dry-run), and dispatch.

## Core changes

Core (graph, synthesis, promotion, RAG, SQL, code graph) must stay
harness-independent: plain CLIs over the workspace layout, invoked locally
or over SSH. No harness-specific logic in core, no second data plane in an
adapter, and no quality regression from hardening/caps/gates — if a
safeguard cuts legitimate data, raise the limit.
