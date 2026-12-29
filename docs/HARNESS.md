# Harness adapter spec — dinomem-neuron

dinomem-neuron is a **harness-agnostic** self-improving memory layer for AI
agents. It is the *neuron* layer on top of the [dinomem](https://github.com/02-dino/dinomem)
base: base owns capture, curation, and recall of memory; neuron owns
learning over that memory. This document is the adapter contract for the
neuron layer. It **extends the dinomem base harness spec**
(`docs/HARNESS.md` in the dinomem repo) — capability contract, flag
conventions, tiers, and fail-closed detection are defined there and apply
here unchanged; this file adds only what the neuron layer needs on top.
Where the two disagree, base wins for shared mechanics and this file wins
for neuron-specific wiring.

## Core vs adapter

**Core (harness-independent, lives in the workspace):**

- L2 relationship graph over memories (`memory_graph.py`)
- L3 synthesis + contradiction detection (`memory_synthesis.py`,
  `contradiction_check.py`)
- L4 promotion of stable insights into always-present knowledge
  (`memory_promote.py`, `generate_topic_index.py`, behavior promotion via
  `skill_extract.py`)
- Docs RAG over long documents/media (`docs_ingest.py` / `docs_search.py`)
- Structured-data store: exact read-only SQL over CSV/JSON/Parquet
  (`data_register.py` / `data_query.py`)
- Code-structure graph, zero-LLM (`code_graph.py` / `code_query.py`)
- Hybrid recall, session search, project-note executor lanes
  (advancer / improver / deleter / daily review), claim discipline
- Procedures, tools, and stores under the workspace (`procedures/`,
  `tools/`, `kb/memory_neuron/`, `kb/vector_db_docs/`, `kb/code_graph/`,
  `kb/data_store/`, `topics/`, `memory/_permanent.md`)

Core code never knows which harness is calling it. It reads and writes the
workspace layout and is invoked as plain CLIs, locally or over SSH.

**Adapter (per-harness wiring, lives in `adapters/<harness>/`):**

- Wrapper skills that teach the harness's agent the exact core CLIs and
  the retrieval-routing discipline
- A config file recording workspace mode/location (no hardcoded paths in
  skills)
- A marker-bounded block in the harness's instruction file
- A `schedules.md` describing which judgment jobs to register on the
  workspace host
- Install / verify / uninstall scripts following the flag conventions below

An adapter is an *operator surface* over an existing workspace. It is
never a second data plane: no duplicate embedding services, indexes, or
bulk extraction inside the harness.

## Capability contract

An adapter may assume / must declare the following (mirrors base spec):

| Capability | Contract |
|---|---|
| Workspace access | `local` path or SSH `remote` (`user@host:/abs/path`). Secrets stay on the workspace host; never copied into the harness. |
| Instruction file | The file the harness always loads (e.g. `AGENTS.md`). Adapter writes only inside its marker block, backup first. |
| Skills directory | Where the harness discovers `SKILL.md` files, or a plain directory the user points the harness at. |
| Session transcript source | Where the harness archives sessions, if it does; core extraction consumes the workspace archive. Adapters do not invent a second extraction path. |
| Scheduler | Host crontab / systemd timers **on the workspace host**. Never ephemeral in-harness timers that die on restart. Installers create no schedules; `schedules.md` documents them. |
| Native memory search | If the harness has one, it stays the curated layer; neuron recall complements it, never replaces or rewrites it. |
| Lifecycle hooks | Optional. Where a harness has hooks (bootstrap, recall gate), an adapter may wire them; where it does not, instruction-file rules + skills carry the same discipline. |
| Config rules | Adapter config is JSON, written by the installer, read by skills. Changing the workspace target requires `--force`. |
| Owner / non-owner lanes | Corpus and session search are **owner-only**. Non-owner audiences get summaries with generic source categories — never tool/vendor names or raw archive content. The base authority-scope gate keeps non-owner directives out of the synthesis pool. |

**MEMORY.md rule:** an adapter never rewrites `MEMORY.md` unless the
harness itself owns that file as generated output (the OpenClaw path,
where topic-index generation owns it). On every other harness the curated
memory file is the harness's, and the adapter leaves it byte-identical.

### Optional capabilities

Not every harness exposes every knob. Adapters **declare** support for
optional capabilities; core must degrade cleanly when one is absent, and
docs must never imply a harness has a knob it does not.

- **Compaction-model config.** Some harnesses let the user/agent pick a
  separate (usually cheaper) model for context compaction, distinct from
  the primary model. Neuron's bulk tiers can anchor on that choice:
  - **OpenClaw:** supported. `agents.defaults.compaction.model` is the
    single anchor for the cheap tier (`procedures/_cheap_model.py`), with
    `DINOMEM_CHEAP_MODEL` as the explicit override. Change the compaction
    model and every no-reasoning bulk job follows.
  - **Muse:** **not configurable.** Compaction is runtime-managed; there
    is no user/agent-settable compaction model vs primary model config,
    and no compaction anchor to read. Bulk jobs (extraction, review, and
    neuron's L3/L4 routing) therefore route to workspace-host
    cheap/reasoning models per neuron's existing model selection (L3 =
    reasoning tier, L4/bulk = cheap tier via `DINOMEM_CHEAP_MODEL` on the
    workspace host), never to a Muse compaction setting.
  - **Generic:** depends on the harness. The adapter declares whether a
    compaction-model config exists and where; absent a declaration, assume
    runtime-managed and route bulk work on the workspace host as above.

## Adapter interface

```
adapters/<harness>/
  install.sh       # idempotent; --dry-run prints plan, writes nothing
  verify.sh        # read-only; exit non-zero on any FAIL
  uninstall.sh     # removes skills/config/block; never workspace data
  README.md        # prerequisites, flags, non-goals
  agents-block.md  # instruction-file block template (marker-bounded)
  schedules.md     # host-side judgment jobs to register manually
  skills/<name>/SKILL.md
```

Flag conventions (all adapters):

- `--workspace PATH` | `--remote user@host:/abs/path` — exactly one.
- `--dry-run`, `--force` everywhere they make sense.
- Harness-specific location flags as needed (Muse: `--muse-home`;
  generic: `--target`, `--skills-dir`, `--instructions`).
- Idempotent re-runs; marker block replaced in place, never duplicated;
  backup of the instruction file before first modification.
- Neuron adapters require the dinomem **base** adapter/config for the same
  harness and warn when it is missing (neuron extends base).

Dispatch: `scripts/install.sh --harness openclaw|muse|generic|auto`.
**No flag = OpenClaw**, exactly as before this spec existed.
`--harness auto` detects OpenClaw vs Muse and **fails closed** when both
or neither are present. **Generic is never auto-selected** — a generic
install is always an explicit choice, because its target/skills/
instruction locations cannot be guessed safely.

## Support tiers

| Tier | Harnesses | Meaning |
|---|---|---|
| **1 — tested** | OpenClaw, Muse | First-class adapters, exercised by the test suite (`test/muse_adapter_test.sh`, OpenClaw installer path). |
| **2 — generic** | Claude Code, Codex, Hermes, Cursor-class, any shell-capable agent | Supported via `adapters/generic/` (neutral skills + instruction block). **Not individually certified** per harness. |
| **3 — spec-only** | Anything else | Implement against this spec + the base spec; no shipped adapter yet. |

## Writing a new adapter

1. Copy `adapters/generic/` as the starting point.
2. Fill in the capability contract for your harness (instruction file,
   skills dir, native memory, hooks, scheduler story).
3. Keep skills harness-neutral except where a native capability genuinely
   differs; keep exact core CLIs identical.
4. Honor the MEMORY.md rule, owner-only corpus gate, host-side scheduling,
   and single-operator cutover (shadow-run, then disable the old lane).
5. Add a temp-dir test mirroring `test/generic_adapter_test.sh`:
   dry-run, install, verify, idempotent re-install, MEMORY.md untouched,
   uninstall, dispatch.
