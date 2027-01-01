# Harness adapter spec — dinomem-neuron

dinomem-neuron is a **harness-agnostic** self-improving memory layer for AI
agents. It is the *neuron* layer on top of the [dinomem](https://github.com/02-dino/dinomem)
base: base owns capture, curation, and recall of memory; neuron owns
learning over that memory. This document is the adapter contract for the
neuron layer. It **extends the dinomem base harness spec**
(`docs/HARNESS.md` in the dinomem repo) — capability contract, flag
conventions, and fail-closed detection are defined there and apply
here; this file adds only what the neuron layer needs on top.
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
  - **Claude Code / Codex / Cursor / Hermes / OpenAI Agents SDK / generic:**
    no compaction-model anchor is declared by these adapters; compaction is
    treated as runtime-managed (or app-managed, for the SDK) and bulk work
    routes on the workspace host as above. If a harness exposes a real
    compaction-model knob, its adapter may declare it here.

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
- `--dry-run`, `--force` everywhere they make sense; `--with-principles`
  on every local harness (optional starter `principles/` set copied into
  the workspace copy-if-absent; uninstall keeps it).
- Harness-specific location flags as needed (Muse: `--muse-home`;
  Claude Code: `--claude-home`; Codex: `--codex-home`; Cursor:
  `--cursor-home`; Hermes: `--hermes-home`; all native adapters also accept
  `--target`, `--skills-dir`, `--instructions`, and `--user` where a
  user/global scope exists).
- Idempotent re-runs; marker block replaced in place, never duplicated;
  backup of the instruction file before first modification.
- Neuron adapters require the dinomem **base** adapter/config for the same
  harness and warn when it is missing (neuron extends base).

Dispatch: `scripts/install.sh --harness
openclaw|muse|claude-code|codex|cursor|hermes|openai-agents-sdk|generic|auto`
(aliases: `claude`, `openai-agents`, `agents-sdk`).
**No flag = OpenClaw**.
`--harness auto` detects among OpenClaw / Muse / Claude Code / Codex /
Cursor / Hermes (home dirs, env homes, CLI on PATH) and **fails closed**
unless exactly one is present. **Generic and openai-agents-sdk are never
auto-selected** — a generic install's locations cannot be guessed safely,
and the SDK is a library integration you opt into explicitly. **ChatGPT
has no local adapter** (no local workspace/shell): `--harness chatgpt`
fails closed pointing at [adapters/chatgpt/README.md](../adapters/chatgpt/README.md),
which documents the remote API/MCP bridge. `scripts/uninstall.sh --harness
<harness>` delegates to the same adapter's uninstaller; no flag selects the
OpenClaw uninstaller.

## Capability matrix

Each harness below has a native adapter, except ChatGPT, which connects
through a remote API/MCP bridge. The *verification* column states how each
was exercised.

| Harness | Instruction surface | Skills / tools surface | Native memory | Scheduler | Verification |
|---|---|---|---|---|---|
| OpenClaw | `AGENTS.md` block + gateway config | workspace skills + plugins/hooks | `MEMORY.md` (generated; topic index owns it) | installer-registered crons on the host | live-tested |
| Muse | `AGENTS.md` block | `~/workspace/custom-skills/` | Muse memory (curated, never rewritten) | host-side, documented in `schedules.md` | live-tested |
| Claude Code | `CLAUDE.md` block (project or `~/.claude/`) | `.claude/skills/` or `~/.claude/skills/` | Claude Code auto memory | host-side, documented | installer-tested |
| Codex (OpenAI) | `AGENTS.md` block (project or `$CODEX_HOME/`) | `$CODEX_HOME/skills/` (default `~/.codex/skills/`; `.agents/skills` via `--skills-dir`) | Codex memories | host-side, documented | installer-tested |
| Cursor | `.cursor/rules/dinomem-neuron.mdc` (`alwaysApply: true`) | `.cursor/skills/` or `~/.cursor/skills/` | Cursor Memories | host-side, documented | installer-tested |
| Hermes | `AGENTS.md` block (auto-loaded context file) | `$HERMES_HOME/skills/dinomem/` (category layout) | `~/.hermes/memories/` (never written) | host-side, documented | installer-tested |
| OpenAI Agents SDK | `instructions.md` fragment via `memory_instructions()` | Python `@function_tool` tools + `RunHooks` memory hooks | app-owned session/store | host-side, documented | installer-tested |
| ChatGPT | custom instructions (curated layer) | remote MCP connector / Custom GPT Action you host | ChatGPT memory (never rewritten) | host-side only; ChatGPT triggers none | documented (no local install) |
| Generic (any shell-capable agent) | instruction-file block (default `AGENTS.md`) | neutral `SKILL.md` skills dir | harness native memory if any | host-side, documented | installer-tested |

*Installer-tested* = temp-dir install / verify / idempotent re-install /
MEMORY.md-untouched / uninstall / dispatch exercised in
`test/harness_adapters_test.sh` (plus the muse/generic suites); not
live-certified inside a running instance of that harness. *Live-tested* =
exercised end-to-end in the maintainers' own running setup.

## Writing a new adapter

1. Copy `adapters/generic/` as the starting point.
2. Fill in the capability contract for your harness (instruction file,
   skills dir, native memory, hooks, scheduler story).
3. Keep skills harness-neutral except where a native capability genuinely
   differs; keep exact core CLIs identical.
4. Honor the MEMORY.md rule, owner-only corpus gate, host-side scheduling,
   and single-operator cutover (shadow-run, then disable the old lane).
5. Add temp-dir tests mirroring `test/harness_adapters_test.sh`:
   dry-run, install, verify, idempotent re-install, MEMORY.md untouched,
   config-change `--force` guard, uninstall, dispatch, auto-detection.
