# dinomem-neuron on OpenAI Agents SDK

Native adapter (see [docs/HARNESS.md](../../docs/HARNESS.md)):
wrapper skills, config, and a marker-bounded instruction block that let
OpenAI Agents SDK operate an existing dinomem-neuron workspace — local, or
remote over SSH — while the memory data plane (archive, indexes, embedding
services, bulk jobs) stays where it already runs.

**Verification status:** installer-tested (temp-dir install / verify /
idempotent re-install / uninstall in `test/harness_adapters_test.sh`).
Unlike OpenClaw and Muse, this adapter has not been live-certified inside
a running OpenAI Agents SDK session by the maintainers — reports welcome.

## Prerequisites

- An existing dinomem-neuron workspace (standard `memory/` layout), local or
  on an SSH host.
- The dinomem **base** OpenAI Agents SDK adapter installed first (neuron
  extends base); the installer warns if no base adapter/config is found.

## Install

```bash
bash scripts/install.sh --harness openai-agents-sdk --remote user@host:/path/to/workspace --target .
# local workspace:  --workspace /path/to/workspace
# user/global scope where supported:  --user
```

Flags: `--workspace PATH` or `--remote user@host:PATH`, `--target DIR`
(default `$PWD`), `--skills-dir DIR`, `--instructions FILE`,
`--user`, `--dry-run`, `--with-principles` (optional starter
`principles/` set copied into the workspace, copy-if-absent), `--force`. Idempotent; backs up the
instruction file before writing its marker-bounded block and backs up an
existing `config.json` before changing it. Changing the configured
workspace requires `--force`.

## Verify / uninstall

```bash
bash adapters/openai-agents-sdk/verify.sh --target /path/to/project
bash adapters/openai-agents-sdk/uninstall.sh --target /path/to/project [--dry-run]
```

Pass the same `--skills-dir`/`--instructions`/`--user` you installed with
if you customized them (verify/uninstall also read the instruction file
back from config). Uninstall removes the wrapper skills, config, and
instruction block; it never touches workspace data or `MEMORY.md` (an installed
`principles/` set is user-owned and kept). Verify
honors `DINOMEM_SSH_OPTS` for non-default SSH identity/known-hosts setups.

## What gets installed

- Wrapper skills in `dinomem-neuron-openai-agents-sdk/skills/` (reference skills; the SDK surface is the Python tools module): `neuron-tools`,
  `retrieval-routing`, `project-notes`, `note-claim`, `dinomem-debug`,
  `synthesize-from-doc` — exact neuron CLIs, retrieval routing, and the
  owner-only corpus/session gate.
- Config at `<skills-dir>/dinomem-neuron-openai-agents-sdk/config.json` (mode,
  workspace, target, skills dir, instruction file, version) — skills read
  it; no hardcoded paths.
- `schedules.md` next to the config: judgment jobs to schedule on the
  workspace host. The installer creates no cron jobs or timers.
- A marker-bounded block in `dinomem-neuron-openai-agents-sdk/instructions.md` (pass to `Agent(instructions=...)` via `memory_instructions()`) (replaced in place).

## Non-goals

No Docker or TEI install. No harness config patching beyond the
instruction block above. No `MEMORY.md` rewrite — your app's session/store (SDK sessions are app-owned) stays
yours. No cron/timer creation. Bulk extraction/review/synthesis stays on
the workspace host; this adapter is the operator surface, not a second
data plane. Compaction-model config is an optional, harness-dependent
capability (see [docs/HARNESS.md](../../docs/HARNESS.md#optional-capabilities));
absent a declared knob, compaction is runtime-managed and bulk model
routing stays on the workspace host.

## Using it in your app

The installer copies three extra files into
`<target>/dinomem-neuron-openai-agents-sdk/`:

- `dinomem_neuron_tools.py` — stdlib-only module wrapping the exact neuron
  CLIs (`tools/hybrid_recall.py`, `tools/session_search.py`,
  `tools/docs_search.py`, `tools/code_query.py`, `tools/data_query.py`) as
  `@function_tool` tools (`NEURON_TOOLS`), plus `DinomemMemoryHooks`
  (`RunHooks`: agent/tool start/end audit log) and `memory_instructions()`.
  It imports cleanly without the SDK installed (tools degrade to plain
  functions), so your unit tests don't need `openai-agents`.
- `example_agent.py` — a runnable `Agent` + `Runner.run_sync` example.
- `requirements.txt` — `openai-agents` (only for running the example / SDK).

```bash
pip install openai-agents
DINOMEM_NEURON_OWNER_LANE=1 OPENAI_API_KEY=... \
  python3 dinomem-neuron-openai-agents-sdk/example_agent.py "what did we conclude?"
```

**Owner gate:** corpus/session tools refuse to run unless the application
sets `DINOMEM_NEURON_OWNER_LANE=1`. The model cannot set env vars, so a
non-owner-facing agent cannot talk its way past it; docs/code/data tools
are not gated, and `data_query` accepts SELECT/WITH only. Workspace config
comes from the installer-written `config.json`, overridable via
`DINOMEM_NEURON_CONFIG` / `DINOMEM_NEURON_WORKSPACE` / `DINOMEM_NEURON_REMOTE`;
`DINOMEM_NEURON_PYTHON` pins the workspace interpreter and
`DINOMEM_NEURON_HOOK_LOG` enables the hooks' JSONL audit log. Uninstall
removes the module, example, skills, config, and instruction fragment —
never workspace data.
