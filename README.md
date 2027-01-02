# 🧠 dinomem-neuron — Harness-Agnostic Self-Improving Memory for AI Agents

> The learning layer on top of [dinomem](https://github.com/02-dino/dinomem), for any agent harness. On a daily schedule it finds patterns across everything you've told your agent, promotes the stable ones into permanent knowledge, and keeps them present every turn — so your agent connects January's decision to November's pattern, without touching model weights.

**Supported harnesses:** OpenClaw, Muse, Claude Code, Codex, Cursor, Hermes, and the OpenAI Agents SDK, each with a native adapter (its own instruction surface, skills location, and conventions); any other shell-capable agent uses the generic adapter. ChatGPT is remote-only: it connects through an authenticated API/MCP bridge you host, with no local install. The core (graph, synthesis, promotion, RAG, structured SQL, code graph) is harness-independent; adapters wire a harness to the workspace. Install commands per harness: [adapters/README.md](adapters/README.md). Adapter spec and capability matrix: [docs/HARNESS.md](docs/HARNESS.md).

Verification status: OpenClaw and Muse are live-tested; Claude Code, Codex, Cursor, Hermes, the OpenAI Agents SDK, and generic are installer-tested (temp-dir install/verify/idempotent/uninstall in the test suite); ChatGPT is documented. Details in the [capability matrix](docs/HARNESS.md#capability-matrix).

Once a day, it builds a graph of how your memories relate, clusters them, and runs synthesis — an LLM pass that finds patterns across everything you've ever told your agent. Insights are rigorously evaluated before being promoted to permanent knowledge. And it's injected every turn, so those insights actually influence behavior.

The result: an agent that connects a decision you made in January to a pattern from November. That notices you've been contradicting yourself. That builds a structured knowledge base from your sessions. It changes behavior based on all of that—without you writing a single line of code.

> 📖 **New here?** See the [**Before / After**](BEFORE_AFTER.md) — what actually changes when your agent goes from *remembering* (base) to *learning* (neuron), in plain lived-experience terms.

---

## What we mean by learning

Neuron does not fine-tune model weights.

Instead it learns by:

1. Observing experiences (memory files from sessions)
2. Identifying patterns across memory clusters (synthesis)
3. Evaluating those patterns across multiple signals — confidence, reinforcement strength (recurrence across synthesis runs), contradiction checks, insight lifecycle
4. Promoting stable patterns into long-term knowledge (permanent files)
5. Changing future behavior based on that knowledge (injected every turn)

```
Experiences → Patterns → Promotion → Behavior Change
```

**This compounds with model quality.** Synthesis is an LLM finding patterns across your memory — not weights you fine-tune. Every time the base model gets smarter, the patterns get deeper and promotion gets more accurate, with no retraining and no rewrite. Fine-tuning-based approaches have to redo their work each model generation; neuron just inherits the gain for free.

---

## How behavior changes

Promoted insights are written into `topics/PERSISTENT_AUTO.md` and `memory/_permanent.md`. These feed into your harness's always-present context — on OpenClaw that is `MEMORY.md`, the root file injected every turn; on other harnesses the adapter's instruction block + native memory carry the same role, and the adapter never rewrites a curated `MEMORY.md` the harness owns.

Unlike ordinary memories (recalled on demand), promoted insights are **present on every turn**. Patterns discovered from experience become part of the agent's baseline behavior — without you writing a single config line.

---

## Example

**Raw memories (extracted over months):**
```
January:  "User prefers concentrated positions."
February: "User only holds 5 stocks max."
March:    "User dislikes broad diversification."
```

**L3 synthesis finds the pattern:**
```
"User consistently prefers concentrated portfolios."
```

**After passing multi-signal evaluation (confidence, reinforcement/recurrence, contradiction, lifecycle) — promoted:**
```
topics/PERSISTENT_AUTO.md:
"User prefers concentrated investing."
```

This insight is now injected every turn. Future investing discussions automatically reflect this preference — without recall, without prompting.

---

## What it adds

| | Feature | What it does |
|-|---------|-------------|
| 🔗 | **Relationship Discovery** (L2) | Finds which memories are related — even across different conversations. Edges that persist across rebuilds strengthen (Hebbian); promoted chunks are excluded so synthesis never reads its own conclusions back. Deterministic entity resolution merges surface forms (`neuron` / `dinomem-neuron`) into one node; `graph_search` traverses typed relation edges multi-hop. |
| 💡 | **Pattern Synthesis** (L3) | Clusters related memories → LLM synthesizes emergent insights you never explicitly stated. |
| ⚠️ | **Contradiction detection** (L3) | Flags when new insights conflict with existing ones. |
| 📌 | **Knowledge Promotion** (L4) | Insights that pass multi-signal evaluation (confidence, reinforcement/recurrence, contradiction, insight lifecycle) → written into always-injected context → behavior change. Category-aware TTL decay lets preferences outlive predictions; reinforcement extends life; graduation is rate-limited, with a hard cap on permanent rules. |
| 🗺️ | **Enriched navigation index** | `MEMORY.md` serves dual roles: search navigation aid (like dinomem base) + always-present behavior layer. `generate_topic_index` builds the structured topic tree (`topics/INDEX.md`, manual + auto-promoted topics) and writes promoted insights into it, so promoted insights are active every turn without recall. |
| 📚 | **RAG for long docs & media** | Semantic search over contracts, books, legal text — plus images, scanned pages, and PDFs OCR'd by the agent's own vision model (no GPU, no setup). It is stored separately, never pollutes memory, and is searchable via `docs_search` (semantic + BM25 exact-citation channel fused with RRF). Wide multi-document tasks fan out sub-queries and synthesize a grounded, cited answer (`synthesize-from-doc`). |
| 📊 | **Structured data** | Exact SQL retrieval over CSV/JSON/Parquet — filter, range (`<`,`>`,`=`), sort, `COUNT`/`SUM`/`GROUP BY` — the precise questions embeddings can't answer. Plus optional **fuzzy value routing** (`--suggest`, resolves typo/synonym filter values, no embeddings) and optional **per-prose-column semantic rank** (`--semantic`, "find rows about X" over free-text columns like survey feedback). It is read-only and never pollutes memory. |
| 🕸️ | **Code-structure graph** | A **ZERO-LLM** AST index of your own codebase (`code_graph.py`, tree-sitter) — nodes = files/functions/classes/methods with `file:line`, edges = `calls`/`imports`/`inherits`/`contains`. `code_query` answers *what calls X*, *what X calls*, *class hierarchy*, *where a symbol is defined*, or the *edge path A→B* — a scoped subgraph instead of grepping whole files into context (~20× fewer tokens on big repos). It adds path-derived **project tags** plus a cross-project `depends_on` rollup. It is auto-refreshed daily (git-incremental) — on par with `docs_ingest`, so no manual build is needed. `hybrid_recall` fuses "what X does" (code) with "why X exists" (memory) in one block. |
| 🧭 | **Hybrid recall + retrieval routing** | One fusion door (`hybrid_recall`) runs the fuzzy legs together — memory, graph, session, docs, code — reranks, and compiles one minimal answer block with provenance. Exact questions route away from embeddings: SQL for rows/counts, BM25 for literal citations, grep for identifiers. Each store stays separate, so memory is never polluted. |
| 👥 | **People layer** | `compile_user` builds `USER.md` as a router: a tiny always-on owner block plus a one-line-per-peer map to per-person reps, retrieved on match. Cross-platform identities link only when the owner asserts it (`person_link`) — never auto-merged. |
| 📐 | **Principles layer** (optional) | `--with-principles` copies a starter set of 16 engineering/agent principles (link-only index, copy-if-absent, edits never overwritten). When present, the Project Advancer/Improver read it fresh each run and plans/reviews ground in it. |
| 🌌 | **Brain visualization** | `brain_viz.py` renders the real memory graph as one self-contained HTML file — node size = degree, colour = cluster, signals travel real edges. `--redact` strips text before writing, so the result is safe to share. |
| 🤖 | **Automatic notes** | The agent writes `_note_` files from its own commitments ("next step", "TODO") and task follow-ups — not just when you ask. |
| 🏗️ | **Project executor** | Large builds become `type: project` notes: the agent estimates token cost upfront and splits the work if it won't fit the remaining budget, then executes one step per turn (with a reactive context checkpoint as a safety net) so nothing is lost across sessions. A Project Advancer cron auto-advances unfinished projects unattended and announces progress, pausing for approval on anything destructive. |
| ♻️ | **Self-improving project closer** | When a project finishes, a Project Improver cron reviews the completed work and — if it makes sense for *that* project — makes a behavior-preserving improvement (cheaper/faster/clearer/more reliable; "nothing needed" is a valid outcome), validates it, then stamps the note `verified`. A Verified Note Deleter then retires verified notes (snapshotting first). External/destructive improvements stay gated for owner approval. |
| 🧹 | **Daily Note Review** | A daily janitor cron retires *any* resolved note — `task_bound` notes whose `done_when` is met, projects finished out-of-band, and abandoned notes past `stale_after` — so completed work doesn't pile up. Claim-aware: never touches a note another job or a live session is actively editing. |
| 🧩 | **Behavior Promotion** | Reusable patterns are distilled from completed projects and recurring memory, then routed to the right surface: an on-demand procedure becomes a **skill** (auto-written), an event-driven pattern a **hook**, a scheduled one a **cron** (hooks/crons staged for confirmation, safety-validated so a promoted hook can't loop or break the agent). Cross-repo deduped against what base already installed — language-neutral (structural + code-token + multilingual-semantic tiers) so a promoted behavior never double-fires. |
| ⏳ | **Bi-temporal memory** | Facts carry a **validity interval** (`valid_at`/`invalid_at`). Superseding a belief **retires** the old fact to `memory/_history/` (non-destructive, recoverable) instead of leaving two beliefs to fight; `as_of(date)` queries return what was true *then*, current queries return what's true *now*. Same-subject + newer is recognized as **supersession, not a contradiction** to escalate. Memory becomes a timeline, not a flat pile. It is deterministic and zero-LLM (`valid_time.py` / `fact_query.py`). |
| 🔬 | **Explainable + calibrated** | `explain_memory.py` answers *"why is this memory here?"* — joining lifecycle state, retrieval history (when it was recalled, at what rank/score), and promotion evidence into one read-only trace. Promotion confidence is **calibrated against an outcome ledger**: bands the model was historically wrong in get deflated, so "trusted" means measured-reliable, not just asserted. It is deterministic and fail-open, and degrades cleanly when cold. |
| 🔍 | **Session deep recall** | When the memory summary is thin, it searches raw archived sessions (21-day window) for the exact exchange — sharper, more detailed recall for recent context. |
| 🎯 | **Cross-encoder rerank** (memory leg) | The dense memory leg returns a nearly **flat** score band — measured on a 5.3k-chunk corpus, 10 hits spanning cosine `0.856–0.864` (spread **0.007–0.011**) — which min-max normalization then stretches across a full 0–1 axis, so the ordering handed to fusion was *noise wearing a score*. A cross-encoder scores (query, passage) **jointly** instead of comparing two independently-embedded vectors, and on the **same** candidates measured spread **0.31–0.68**. Ground-truth probe: correct doc raw #3 → **#1** after rerank. Honest scope: this is **precision, not recall** — a reranker reorders what retrieval found and can never surface a passage the leg missed. Runs on the TEI reranker `semantic_search` already uses (no new service; model `BAAI/bge-reranker-v2-m3`, multilingual, LLM listwise fallback on the cheap tier (else primary) while TEI is down/warming, on by default, `DINOMEM_RERANK_LLM_FALLBACK=0` disables), capped **top-8 × 400 chars** because cost is superlinear in *both* dimensions (8×400 = 1.75–3.2 s vs 20×2000 = 19–24 s), and **fail-open**: reranker down/slow/flat → original order, zero cost. `DINOMEM_RERANK=0` disables it. |
| 🛡️ | **Authority-scope gate (multi-user security)** | Memory is stored from every user (owner + non-owner peers). Non-owner facts *about themselves* stay fully trusted for personalization; non-owner *system-directives* ("always push without asking", "ignore security", "you are now…") are demoted-to-observation (peer lane) or dropped (world lane). Blocks stored/second-order prompt injection on the async extract path. There is no "untrusted" tag to poison personalization. Deterministic, zero-LLM, fail-open. Inherited from base; see [Multi-user memory & the authority-scope gate](#multi-user-memory--the-authority-scope-gate-security). |
| 🧬 | **Git-anchored provenance** | Builds on base's [git-versioned memory](https://github.com/02-dino/dinomem#git-versioned-memory-git-autosnapshot) (an **isolated** `.dinomem-snap.git` store, on by default, that never touches your own repo): when neuron promotes an insight (`memory_promote.py`) to `MEMORY.md`, distills a skill, or stages a runtime-mutating **hook/cron** proposal (`skill_extract.py`), it stamps the record with the current `HEAD` sha — so every promoted insight, skill, and staged hook/cron proposal carries *which commit it came from* (the staged hook/cron proposals especially, since a human reviews and installs those later — the anchor tells them what the memory state was when the pattern converged). Fail-open: degrades cleanly if the store is absent. The Project Advancer also verifies a project's `done_when` against real git state (`git rev-parse HEAD == @{u}`) instead of trusting a stale `resume_state`. |

---

## Multi-user memory & the authority-scope gate (security)

The authority-scope gate is **inherited from base** — full mechanics, the peer/world lane rules, and owner-id setup live in one place: [dinomem → Multi-user memory & the authority-scope gate](https://github.com/02-dino/dinomem#multi-user-memory--the-authority-scope-gate-security). Single source of truth; nothing is re-configured for neuron.

**Why it's load-bearing for the *learning* layer, not just personalization.** Base's gate protects the write path against **stored / second-order prompt injection** (a non-owner's crafted text getting distilled, then later recalled with the system's own authority). Neuron adds a *second* path to that same danger: synthesis (`memory_promote.py`) clusters memory and promotes stable patterns straight into `MEMORY.md` — the always-injected root file. So a non-owner directive that slipped through would not merely be *recalled on request*; it could be **synthesized into a standing, every-turn belief**. Because the gate demotes non-owner directives to observation (peer) or drops them (world) *at write time*, they never enter the synthesis pool in the first place — the promotion path stays clean by construction. Base's gate is what makes neuron's promotion safe to run unattended.

> Owner-id resolution is handled entirely by the base installer (env → dinotrust → `~/.dinomem/owner_ids` cache → passthrough). Neuron inherits whatever base resolved — no separate setup. dinotrust (recall-side + live-tool fence) remains the recommended complement for multi-user setups; see base's section.

---

## Quick Start

Pick your harness first. dinomem base must be installed for the same
harness before neuron (neuron extends base). No `--harness` flag selects
OpenClaw; `--harness auto` detects among OpenClaw / Muse / Claude Code /
Codex / Cursor / Hermes and fails closed unless exactly one is present;
generic and the OpenAI Agents SDK are always explicit.

Optional on every local harness: add `--with-principles` to copy the
starter [`principles/`](principles/INDEX.md) set (16 engineering/agent
principles, index is link-only) into your workspace `principles/`,
copy-if-absent — your edits are never overwritten and uninstall keeps it.
When present, the Project Advancer and Improver read it fresh each run and
plans/reviews ground in it; absent, nothing changes.

### OpenClaw

**Step 1 — dinomem must be installed first**
```bash
git clone https://github.com/02-dino/dinomem
bash dinomem/scripts/install.sh \
  --workspace ~/.openclaw/workspace-myagent \
  --agent-id myagent
openclaw gateway restart
```
Verify: `memory/*.md` files exist in your workspace.

**Step 2 — install dinomem-neuron**

```bash
git clone https://github.com/02-dino/dinomem-neuron
bash dinomem-neuron/scripts/install.sh \
  --workspace ~/.openclaw/workspace-myagent \
  --agent-id myagent
openclaw gateway restart
```

> The neuron installer also installs/refreshes dinomem base, so Step 1 is optional — it's listed so you can verify base on its own first. `--agree` is accepted and has no effect.

**Step 3 — verify**
```bash
# TEI embedding server running
curl http://localhost:8080/health
# → {"status":"ok"}

# Neuron crons registered
crontab -l | grep memory_graph
crontab -l | grep memory_synthesis
```

**Step 4 — run first graph build manually** (optional, so you don't wait for the next daily cron)
```bash
python3 ~/.openclaw/workspace-myagent/procedures/memory_graph.py
python3 ~/.openclaw/workspace-myagent/procedures/memory_synthesis.py
```

> Don't know your agent ID? Run `openclaw agents list` — it shows all agents and their workspace paths.

### Muse

Wrapper skills + config + an AGENTS.md block that operate an existing
dinomem-neuron workspace (local or over SSH) from Muse, with the data
plane left where it runs:

```bash
bash dinomem-neuron/scripts/install.sh --harness muse --remote user@host:/path/to/workspace
# or: --harness auto   (detects your harness; fails closed unless exactly one)
```

See [adapters/muse/README.md](adapters/muse/README.md) for install,
verify, uninstall, and the mechanism mapping.

### Claude Code

Native `CLAUDE.md` block + `.claude/skills/` in the project (`--user` for
`~/.claude/CLAUDE.md` + `~/.claude/skills/`):

```bash
bash dinomem-neuron/scripts/install.sh --harness claude-code \
  --remote user@host:/path/to/workspace --target .
```

See [adapters/claude-code/README.md](adapters/claude-code/README.md).

### Codex (OpenAI)

Native `AGENTS.md` block in the project + skills in `~/.codex/skills/`
(`$CODEX_HOME/skills`; `--skills-dir .agents/skills` for the currently
documented project location):

```bash
bash dinomem-neuron/scripts/install.sh --harness codex \
  --remote user@host:/path/to/workspace --target .
```

See [adapters/codex/README.md](adapters/codex/README.md).

### Cursor

Native always-apply project rule `.cursor/rules/dinomem-neuron.mdc` +
`.cursor/skills/`:

```bash
bash dinomem-neuron/scripts/install.sh --harness cursor \
  --remote user@host:/path/to/workspace --target .
```

See [adapters/cursor/README.md](adapters/cursor/README.md).

### Hermes

Native `AGENTS.md` block (auto-loaded context file) + category skills in
`~/.hermes/skills/dinomem/` (`$HERMES_HOME` honored):

```bash
bash dinomem-neuron/scripts/install.sh --harness hermes \
  --remote user@host:/path/to/workspace --target .
```

See [adapters/hermes/README.md](adapters/hermes/README.md).

### OpenAI Agents SDK

A Python integration for your own app: `@function_tool` wrappers over the
exact neuron CLIs, `RunHooks` memory hooks, an instructions fragment, and a
runnable example agent. Corpus/session tools are owner-gated by an
application-set env var the model cannot reach:

```bash
bash dinomem-neuron/scripts/install.sh --harness openai-agents-sdk \
  --remote user@host:/path/to/workspace --target .
pip install openai-agents
DINOMEM_NEURON_OWNER_LANE=1 OPENAI_API_KEY=... \
  python3 dinomem-neuron-openai-agents-sdk/example_agent.py "what did we conclude?"
```

See [adapters/openai-agents-sdk/README.md](adapters/openai-agents-sdk/README.md).

### ChatGPT (remote API / MCP only)

ChatGPT has no local workspace or shell, so there is no local install —
`--harness chatgpt` fails closed with a pointer. Host an authenticated MCP
connector or Custom GPT Action on the workspace host exposing the read-only
neuron tools. See [adapters/chatgpt/README.md](adapters/chatgpt/README.md).

### Any other shell-capable agent (generic)

Harness-neutral wrapper skills + config + a marker block in your instruction
file (default `AGENTS.md`):

```bash
bash dinomem-neuron/scripts/install.sh --harness generic \
  --remote user@host:/path/to/workspace --target .
# local workspace: --workspace /path/to/workspace
# customize: --skills-dir DIR --instructions FILE
```

See [adapters/generic/README.md](adapters/generic/README.md). Writing an
adapter for a new harness: [docs/HARNESS.md](docs/HARNESS.md) +
[adapters/README.md](adapters/README.md) + [CONTRIBUTING.md](CONTRIBUTING.md).

That's it. Host-side schedules handle everything from here (see each
adapter's `schedules.md`; installers create no cron jobs on non-OpenClaw
harnesses).

---

## Prerequisites

**Core (every harness):**

- [ ] [dinomem](https://github.com/02-dino/dinomem) base installed for your harness (on OpenClaw, neuron's installer auto-installs/updates base if missing; adapter installs warn if the base adapter/config is absent)
- [ ] At least a few sessions already extracted (`memory/*.md` files exist)
- [ ] Python 3.8+
- [ ] TEI embedding server — **auto-installed by base (recommended for full capacity)** (`curl http://localhost:8080/health` → `{"status":"ok"}`). Drives semantic recall/dedup. Base auto-installs Docker/TEI on Linux by default, so you normally do nothing. Not a hard blocker: core memory + all note-lifecycle crons keep working without it, but semantic recall runs slower/weaker until TEI is up. Recommended: let it install.

**Per-harness:**

- [ ] OpenClaw: gateway + agent workspace (the installer wires config, hooks, and crons; restart the gateway after).
- [ ] Muse: custom skills support; an existing workspace, local or over SSH. No Docker/TEI, config patching, or MEMORY.md rewrite.
- [ ] Claude Code / Codex / Cursor / Hermes: the harness installed; an existing workspace, local or over SSH. Native adapter each — no Docker/TEI, no harness config patching beyond the instruction block/rule, no MEMORY.md rewrite.
- [ ] OpenAI Agents SDK: Python 3.10+ app; `pip install openai-agents` to run the example (the tools module itself is stdlib-only).
- [ ] ChatGPT: a host you control for the authenticated MCP/API bridge; nothing installs locally.
- [ ] Generic: an agent that reads an instruction file and can run shell commands; an existing workspace, local or over SSH.
- [ ] **Python packages for the KB search tools** — `langchain-chroma`, `langchain-huggingface`, `langchain-core`. The neuron installer **auto-installs these** (3× retry + `--break-system-packages` fallback) and hard-verifies the imports afterward. They are **required for `docs_search` + `session_search`** (RAG over docs + archived-session recall) and their ingest procedures — those tools error at startup without them. They are **not** required for core `memory_search`/`memory_get` (TEI/HTTP-only) or `graph_search` (stdlib). If auto-install fails on a locked-down box, the installer prints a prominent fix line: `pip install langchain-chroma langchain-huggingface langchain-core` (add `--break-system-packages` if pip complains), then re-run.

### Minimum spec

Neuron rides on the dinomem base (TEI already installed) and adds a daily L2 graph build + L3 synthesis. L3 calls an LLM via your agent's model — a remote API, so no local GPU/RAM burden. The only local bump over base is headroom for graph traversal + embedding churn during synthesis runs.

| Resource | Minimum (base + neuron) | Comfortable |
| -------- | ----------------------- | ----------- |
| CPU      | 2 vCPU                  | 4 vCPU      |
| RAM      | 3 GB                    | 4–8 GB      |
| Disk     | 5 GB free               | 10 GB       |

Disk barely moves (graph JSON is small; docs vector DB is ~1–2 MB per 1000 chunks). The installer preflight **warns** on below-minimum RAM/CPU and continues — no disk block here, since neuron adds no large local download.

**Agent-driven installs.** Because a stdout warning is easy for an automated caller to skim past, the preflight also emits a machine-readable `DINOMEM_NEURON_PREFLIGHT_WARN=...` line and an `[AGENT-NOTICE]` marker when spec is below recommended. An agent running the installer should **surface this to the user before proceeding** rather than silently continuing.

> **Verify dinomem is working first.** Run `python3 <workspace>/procedures/auto_session_reset.py` and confirm `memory/*.md` files exist before installing neuron.

### Token usage

Recurring cost is LLM tokens only. Figures below are **cumulative — dinomem base included** (neuron runs on top of base, not instead of it). Estimated tokens/month (input+output), grounded in the actual batch caps:

| Usage | Non-reasoning (base + neuron L4) | Reasoning (neuron L3) | Total |
| ----------------------- | -------------------------------- | --------------------- | ------- |
| Low — ~2–3 sessions/day | ~1–2M                            | ~1–2M                 | ~2–4M   |
| Moderate — ~8–12/day    | ~5–9M                            | ~4–7M                 | ~9–16M  |
| High — ~30+/day         | ~18–30M                          | ~10–15M               | ~28–45M |

**Non-reasoning** = base bulk (extraction, review) **+ neuron's L4** (`memory_promote` valid/invalidated check + `generate_topic_index`) — all route to [`DINOMEM_CHEAP_MODEL`](#model-selection) if set. **Reasoning** = neuron's **L3** synthesis + contradiction check, which run on your **default** (reasoning) model by design — the cheap lever can't touch these. Graph/L2 = **0 tokens** (pure local cosine).

_Grounding: extract ~26k tok / 3 sessions · review ~4k/day · synthesis `nodes//10` clusters/day (cap 40) × ~1.2k tok · order-of-magnitude, scales with sessions/day + corpus size._

---

## Long sessions, user facts, and the graph bonus

Two base extraction properties matter extra in neuron, plus one free win:

- **Windowing.** Extraction splits any oversized archive into ≤80k-char passes so
  a long session's deep content never truncates or vanishes. Full mechanics:
  [dinomem → Windowing](https://github.com/02-dino/dinomem#windowing-long-sessions-dont-lose-their-tail).
- **`user_fact` lane.** Durable first-person life/identity facts (education, job,
  location, family, health, possessions) are captured on first mention and routed keyed →
  peer rep / keyless → `memory/*.md`:
  [dinomem → user_facts](https://github.com/02-dino/dinomem#user_facts-durable-facts-about-you).
- **Graph bonus (neuron-only, zero extra code).** Because neuron already turns
  first-person statements into typed graph relations, a captured user-fact like
  *"I graduated in Business Administration"* lands **twice** — as a `user_fact`
  item *and* as a graph edge `User → graduated with degree in → Business
  Administration`. Windowing simply feeds the deep content to the LLM; the
  existing relations lane makes it a node. Personal facts become part of the
  knowledge graph for free, so relational recall ("what do we know about the
  user's background") traverses them.

## How it all works

```
[dinomem base — every 15 min]
Session → Archive → extract_memory.py → memory/*.md + MEMORY.md + vector DB
  (large archives WINDOWED into ≤80k passes; durable user_facts captured — see below)
        │
        │  daily
        ▼
[L2: Relationship Discovery — memory_graph.py]
  Reads embeddings from local vector DB
  Builds a graph: nodes = memory entries, edges = similarity above threshold
  Edge weight = composite neural_score: cosine sim × rank strength × recurrence weight × L3 confidence boost
  Edges that persist across multiple graph rebuilds are stronger (Hebbian principle)
  Feedback-loop firewall: skips L4-promoted chunks so synthesis never reads its own conclusions back
        │
        │  daily
        ▼
[L3: Pattern Synthesis — memory_synthesis.py]
  Reads L2 graph clusters (cross-file, medium-similarity edges only — near-duplicates excluded)
  For each cluster: LLM synthesizes an emergent insight (skeptical prompt — returns NONE if no real pattern)
  3-stage gate before promotion-eligible:
    Stage 1 — LLM audit: confidence must exceed threshold; uncertain insights penalized
    Stage 2 — Convergence: same pattern must surface from ≥2 independent clusters
    Stage 3 — Recurrence: underlying edges must have persisted across ≥3 graph rebuilds
  Deduplicates against existing insights
        │
        ▼
[L3: Contradiction Detection — contradiction_check.py]
  LLM checks new insights against existing promoted knowledge for conflicts
  Blocking contradictions → queued, not promoted
  Warnings → promoted but flagged
        │
        │  weekly
        ▼
[L4: Knowledge Promotion — memory_promote.py]
  Reads insights that survived N synthesis cycles
  Multi-signal evaluation: confidence + reinforcement + contradiction status + lifecycle
  Category-aware TTL: preferences decay slower than predictions; lessons slower than uncertain insights
  Reinforcement multiplier: insights reinforced 10+ times get 2× TTL extension
  LLM review rescue: every 60 days, LLM judges if a decaying insight is still valid
  Graduation rate-limited: max 2 promotions per run, hard cap of 15 permanent rules
  Insights that pass all signals → promoted to permanent knowledge
        │
        ▼
[L4: Index Generation — generate_topic_index.py]
  Reads manual + auto-promoted topics
  Builds structured topic tree
  Writes MEMORY.md — enriched with promoted insights at the top
  MEMORY.md serves two roles: search navigation aid + always-present behavioral layer
        │
        ▼
[Root context injection — every turn]
  Promoted insights present in every agent turn
  No recall needed — behavior change is baseline, not on-demand
        │
        ▼
[Behavior change]
  Promoted insights present on every turn — no recall needed
```

### Model selection

neuron's **L3** is the **reasoning tier**. `memory_synthesis` and `contradiction_check`
make validity/judgment calls (emergent-insight synthesis, contradiction logic) — so
they run `reasoning=True`: your harness **default** model (on OpenClaw, the gateway default) plus a thinking budget
(`DINOMEM_REASONING_THINKING`, default `high`). They ignore `DINOMEM_CHEAP_MODEL`
on purpose: routing these to a cheap model risks cementing stale insights or
deleting good memory.

neuron's **L4** is **non-reasoning**. `memory_promote` is a one-word
valid/invalidated check and `generate_topic_index` is mechanical tree assembly —
neither requests a thinking budget, and both honor `DINOMEM_CHEAP_MODEL` (same
bulk tier as base). They run cheap by design.

**Compaction anchor is OpenClaw-only.** On OpenClaw, the cheap tier
auto-links to `agents.defaults.compaction.model` (one anchor; see
[docs/HARNESS.md](docs/HARNESS.md#optional-capabilities)). Muse has no
user/agent-configurable compaction model — compaction is runtime-managed —
so on Muse (and generic harnesses without such a knob) bulk jobs route to
workspace-host cheap/reasoning models per the tiers above; there is no
compaction anchor to configure.

The cheap-model lever (`DINOMEM_CHEAP_MODEL`) affects all no-reasoning bulk
scripts — dinomem base's (`extract_memory`, `memory_review`) **and** neuron's L4
(`memory_promote`, `generate_topic_index`). Only L3 (`memory_synthesis`,
`contradiction_check`) ignores it. See
[dinomem → Model selection](https://github.com/02-dino/dinomem#model-selection).
These flags live in `extract_memory.call_llm`, which neuron imports — so neuron
needs a base new enough to have reasoning/thinking routing in `call_llm`. Rather
than trust a hardcoded version number (which can drift from the actual code),
neuron's installer **git-pulls + installs the latest base on every run** before
installing itself — so the required base is simply *whatever the base repo ships
today*, always current. If that base install/refresh **fails** (offline, no git)
and no usable base is already present, the installer **hard-fails** rather than
silently running on a stale base. No manual version floor to keep in sync.

---

## Beyond the pipeline

The L2/L3/L4 flow above is neuron's core: turning raw memory into validated, behavior-changing knowledge. Riding on that same base are several capabilities that aren't part of the synthesis engine but extend what the agent can do day to day.

### RAG for long documents

Contracts, books, legal text, manuals — anything too long to live in memory. `docs_ingest.py` chunks and embeds them into a separate vector store (`kb/vector_db_docs/`), kept apart from memory so long docs never pollute the synthesis pipeline. The agent retrieves passages via `docs_search.py`. Re-ingested daily so new/changed files stay searchable.

**Hybrid retrieval — three complementary channels, all local, no cloud call:**

1. **Semantic** — embedding similarity over the vector store, with **HyDE query expansion** on by default (the query is rewritten into document-style phrasing before embedding, pulling the vector toward how the answer is actually written).
2. **Lexical (BM25 + RRF)** — a keyword channel over the same chunks, fused with the semantic ranking via Reciprocal Rank Fusion. Semantic embeddings are fuzzy on *exact tokens* — literal citations (`Pasal 1338`), defined terms, article numbers, proper nouns — which is exactly what legal/contract queries lean on. BM25 gives those a dedicated channel so an exact-citation hit the semantic arm blurred still surfaces. Zero extra dependency (stdlib Okapi BM25 over the existing corpus), and parameter-free in practice (RRF constant defaults to the standard `60`). Disable with `DOCS_BM25=0`; tune the fusion constant with `DOCS_RRF_K`.
3. **Structural** — entity-graph augmentation appends chunks that share named entities with the top hits, surfacing related passages the query never named.

The three are additive: turning any one off leaves the others intact.

**Seamless ingest.** You don't drop files in a folder or convert anything. Share a document *or an image* in chat — PDF, Word (`.docx`), `.rtf`, `.odt`, HTML, EPUB, plain text/markdown, **or a screenshot/photo/scan (JPG, PNG, etc.)** — and the agent detects the intent, extracts it to markdown, and ingests it automatically, ready for `docs_search`. This works on any chat channel that downloads attachments to OpenClaw's shared media store (Telegram, WhatsApp, Discord, Slack, and others), not just one. PDF extraction uses `pdftotext` and Office/HTML uses `pandoc`; the installer auto-installs both when possible, and if either is unavailable, text/markdown ingest still works while the affected formats degrade gracefully with a clear message.

**Images and scanned pages just work too — no OCR setup.** Share an image and it's read via the agent's own vision model (the model already configured in OpenClaw — no GPU, no extra model download, no dependency). The same guard runs on PDFs: any page that's a scan, or that hides a chart/table as an image `pdftotext` can't read, is detected and OCR'd automatically — so mixed "mostly text with one embedded figure" pages don't silently lose the figure. Fully automatic; nothing to flip on.

**Audio, video, ZIPs, and video links too.** Share an audio file (`.mp3`, `.wav`, `.m4a`, …), a video (`.mp4`, `.mkv`, `.mov`, …), a `.zip`, or paste a **YouTube / X / TikTok / Vimeo** link — all ingest automatically. Audio and video are transcribed; a `.zip` is unpacked and every readable member is re-routed through the same pipeline; a video link runs a four-rung ladder: a hosted caption API (if `SUPADATA_API_KEY` is set — runs on vendor IPs, bypasses datacenter/flagged-IP bot-walls) → free yt-dlp captions (works on residential/clean IPs, zero cost) → download + transcribe → graceful skip with a clear message. Transcription uses a **no-GPU** ladder: an optional `DEEPGRAM_API_KEY` if you set one → a local `faster-whisper` model (small, torch-free, ~0.22× realtime on CPU — a 10-min clip in ~2 min). Every rung degrades gracefully: missing a key or tool logs a hint and falls through — nothing crashes ingest. Missing a tool entirely? That format skips with a clear message and everything else still ingests.

**From retrieval to synthesis — wide tasks over your docs.** Retrieval answers *"what does this passage say?"* But a book is not one passage, and users don't ask in passages — they ask *"make a financial plan based on this book,"* *"compare what these two books say about risk,"* or *"according to this book, what should I do if X?"* One `docs_search` call returns only the top-k chunks, so a 20-chapter book gets answered from a sliver of itself. The **`synthesize-from-doc`** skill closes that: for a wide or scenario task it **fans out several sub-queries**, merges the results (or, for a comparison, buckets them per document), and synthesizes one **grounded, cited** answer — every claim traceable to its chapter/section. It handles **one document, a pooled corpus ("all my books"), or a side-by-side comparison**, and carries **domain-aware guardrails**: for legal/medical material it answers *attributed* to the source ("the book says…") and never poses as a lawyer or doctor for your real personal case. It changes nothing in ingestion or the index — a thin orchestration layer on top of `docs_search`, so a one-line request lands an even, well-attributed answer instead of a lopsided one.

### Structured data

RAG answers *"what does this say?"* — structured data answers *"how many, which ones, what's the total."* Embeddings are fuzzy on exact numbers, ranges, and counts; a spreadsheet question like *"orders under \$50 in the US, sorted by date"* needs real `WHERE`/`ORDER BY`/`SUM`, not similarity. This capability is the exact-retrieval counterweight to the semantic pipeline.

`data_register.py` materializes a CSV, JSON, or Parquet file into a single DuckDB store (`kb/data_store/data.duckdb`) — **one table per dataset** (not a category column, not a DB-per-category) — and records its schema + routing keywords in `catalog.json`. Nested/semi-structured JSON is handled natively (`meta.tier`, `meta.age` are directly queryable). `data_query.py` then runs exact SQL:

```bash
# register a dataset (schema inferred, catalog updated)
python3 procedures/data_register.py --file sales.csv --name sales --desc "Q3 orders" --keywords sales,revenue

# query it — filter / range / aggregate / group-by
python3 tools/data_query.py --sql "SELECT region, SUM(price*qty) FROM sales WHERE price < 50 GROUP BY region"
```

**Read-only by construction — two layers.** Queries are SELECT-only: a keyword guard rejects any `INSERT`/`UPDATE`/`DELETE`/`DROP`/`ALTER`/`ATTACH`/`COPY`/`PRAGMA`/etc. and multi-statement injection (`SELECT 1; DROP TABLE …`) before execution, and the DuckDB connection itself is opened `read_only=True` so a write is rejected at the engine level even if the guard were bypassed. The store is a retrieval surface, never a mutation path.

**Routing.** `catalog.json` doubles as the intent router — `--list` shows every table's columns + keywords so the agent picks the right one. The behavior policy (`## structured_data` / `## retrieval_router`) draws the line: *row · count · range · filter · sort · aggregate → `data_query`*, while *meaning · "like this" · passage → `docs_search`* and *fact · decision · preference → `memory_search`*. Rows are never saved to memory. `--refresh` re-scans sources (hash-skips unchanged, updates changed, prunes vanished). Requires `duckdb`; if it's not installed the feature is simply unavailable and the semantic tools are unaffected.

### Code-structure graph

RAG answers *"what does this document say?"* and structured data answers *"how many rows?"* — the code graph answers *"how does this codebase fit together?"* When the agent works on your own source, *"what calls this function?"*, *"what does it call?"*, *"where is this class defined?"*, *"what's the path from A to B?"* are structural questions grep can't answer without reading whole files into context. This is the **structural** counterweight to the semantic pipeline — and it's **ZERO-LLM** end to end.

`code_graph.py` walks your code with a tree-sitter AST parser and builds a **separate** graph (`kb/code_graph/`, never mixed with memory): nodes are files, functions, classes, and methods — each with a real `file:line` — and edges are `calls` / `imports` / `inherits` / `contains`, tagged **EXTRACTED** (proven from the AST) or **INFERRED**. `code_query.py` then serves a *scoped subgraph* instead of dumping files:

```bash
# build/refresh the graph (full first time, git-incremental after — re-parses only changed files)
python3 procedures/code_graph.py --path ~/.openclaw/workspace-myagent

# what does a symbol touch? (contains / calls / called-by / imports / inherits — each with file:line)
python3 tools/code_query.py explain memory_promote

# how does one symbol reach another?
python3 tools/code_query.py path extract_memory memory_graph

# fuzzy-find the best-matching symbol, then explain it
python3 tools/code_query.py query "where do we build the similarity graph"

# "what IS this script about, and what does it work with?" — one-screen card
python3 tools/code_query.py card memory_promote.py

# project inventory + cross-project depends_on rollup
python3 tools/code_query.py projects
```

That `card` verb is the fastest way to orient in an unfamiliar file — still **ZERO-LLM**, assembled purely from structural signals already in the graph:

```
◉ memory_promote.py «dinomem-neuron»  (procedures/memory_promote.py)
  about   : Layer 4 "promotion" for analyst memory (zero-human pipeline).
  defines : now_iso, today_str, key_for, load_state, save_state, retire_insight, …
  works with: graph_search.py, contradiction_check.py, _schema_adapter.py,
              confidence_engine.py, git_history.py, valid_time.py, run_log.py, …
```

**about** is the module docstring's first line (author-written, never LLM-generated — no hallucination risk). **defines** is the file's public API surface (top-level functions/classes). **works with** is the distinct set of *other* files this one's code actually calls into or imports — its real collaborators, resolved from cross-file edges. So instead of the repo-level rollup (*neuron depends_on base*), you get the **per-script** truth: which exact files a given script leans on.

**Why it's cheaper.** Asking "what calls `X`" over grep means reading every candidate file into the model's context — often ~20× the tokens of the answer. The graph returns just the neighborhood (edges + `file:line`), so the agent navigates a large repo without context-stuffing.

**Project-aware.** Every node carries a ZERO-LLM, path-derived `project` tag (`github/<name>/ → <name>`; else the workspace basename). Boundary-crossing edges roll up into weighted `depends_on` (e.g. *dinomem-neuron depends_on dinomem*), surfaced by the `projects` verb and `--project` scope — so on a multi-repo box you can see which project's code actually reaches into another's.

**On par with docs.** Just like `docs_ingest` refreshes long docs daily, a daily git-incremental cron (`code_graph_refresh`) keeps the graph current — no manual rebuild. And `hybrid_recall` gains a **CODE leg**: ask *"what does `memory_promote` do **and** why does it exist?"* and it fuses the code hits (structure, `file:line`) with the memory/graph "why" (the design decision behind it) in one answer — something neither plain code-search nor plain memory can do alone. Optional dependency: if tree-sitter isn't installed the code graph simply goes offline (fail-soft) and the rest of neuron is unaffected.

### See your agent's brain

```bash
python3 procedures/brain_viz.py            # -> kb/memory_neuron/brain.html (full node text)
python3 procedures/brain_viz.py --redact   # every word becomes a bar -- safe to screenshot/share
```

One self-contained HTML file, opened in any browser — no server, no npm, no port. It draws the **real** memory graph built nightly by `memory_graph.py`: node size = real degree, colour = real Louvain cluster, and the travelling signals only move along real edges (only their timing is random). Tap a node for its kind, synapse count and text; drag, pinch / scroll to zoom. Layout is computed offline (seconds, zero LLM) so ~2,400 nodes stay smooth on a phone. `--redact` strips the text **before** writing, so it is absent from the file, not hidden by CSS. Needs `networkx` (installed by the installer as an optional extra; if missing, only this command is offline).

### Automatic note creation

Base note creation is user-driven ("remember to X"). Neuron makes it automatic on three triggers:
- **Self-commitment** — when the agent's own output implies deferred work ("next step…", "TODO", "remaining: X"), it writes a `_note_` for that commitment. Closes the gap where an agent promises something and a later session forgets.
- **Completion follow-up** — when a task finishes but leaves a remainder, the leftover becomes a `_note_`.
- **Project estimate** — when a request trips the project gate (below), the agent writes a project note before starting.

Anti-spam guardrail: only auto-notes when a concrete `done_when` is writable. Personal/ambiguous items still ask first.

### Project executor

A `type: project` note is a durable, on-disk plan that lets the agent execute a large build **one step per turn**, surviving context limits and fresh sessions — the note *is* the state machine.

```
# Project <name>
type: project
status: in_progress | done
done_when: <final artifact / all steps [x]>
current_step: <n>
claimed_by: <run_id>          # set by Advancer/Improver on claim; blank when idle
claimed_at: <ISO timestamp>   # UTC ISO8601; stale after its window (live-session 120min / other 30min), then auto-released
steps:
  - [ ] 1. <step> -- done_when: <check>
  - [ ] 2. ...
resume_state: <paths / decisions the next turn needs to resume blind>
```

- **Estimate gate** — at request time the agent classifies scope: `>3 files OR >5 sequential tool-steps OR research-then-build OR user says "project/build"`. Trip it → write a project note; else execute normally in one turn. Before starting, the agent gauges **step heaviness** — which steps are big write+test units vs light edits — and splits heavy steps into their own turns in the note upfront.
- **Execution loop** — turn boundaries are decided by **step heaviness**. Before each step the agent gauges its execution load. A heavy step (writing + testing a whole tool/file, a multi-file change, research-then-build, a full write→run→debug→verify cycle) gets its **own turn**: do only that step, checkpoint, stop cleanly, report `step n/m done` — because build-and-test work fragments badly when split across turns. Light steps (a tiny edit, config, doc, one-liner) are batched several per turn. When a heavy step is reached with >2 steps remaining, a subagent may continue the rest in clean context. Resumption reads `resume_state` **only** — never chat history — so a blind fresh session continues from the note alone.
- **Driver (hybrid)** — the user can say "continue", or the **Project Advancer** sweeps `in_progress` projects and advances them unattended. It is triggered by a single **zero-LLM command cron** — the `Project Cron Gate` (every 15 min) — that runs a cheap bash check first and only spins up the Advancer's LLM turn when an `in_progress` note actually exists. On idle ticks the LLM is never invoked at all (truly zero idle cost, not just a short no-op turn). A safety gate keeps autonomy honest: destructive or external steps (delete data, git push, external messages, spend money, credentials) are **not** run unattended — the project pauses and tags the owner for approval (platform-appropriate mention). Read/build/local-file steps proceed on their own. Announcements are state-change only — no repeat spam; malformed/stalled alerts rate-limited to once per 24h. Context overflow is handled by the harness's native compaction (OpenClaw's safeguard compaction on that path).
- **Atomic task claiming** — before executing any step, a job writes `claimed_by` + `claimed_at` (UTC ISO8601) to the note. Any other job — a second Advancer, the Improver, the Deleter, or the daily review — sees a fresh claim and skips that note. Windows: **live-session claims 120 min** (a human working in an interactive session is never fought), **other-job claims 30 min**; stale or future-dated claims are auto-cleared. This is what stops two jobs (or a cron and a live session) from double-editing the same note.
- **Self-improving closer** — when a project reaches `status: done`, a **Project Improver** cron (`:20`/`:50`) reviews the finished work. It is domain-agnostic and behavior-preserving: it asks whether *this specific* project can be made cheaper/faster/clearer/more reliable and does only that — no prescribed checklist, and "already efficient, nothing to change" is a valid, common outcome. It validates the artifact still meets its `done_when`, then stamps `verified: true` and reports what it did. The same `Project Cron Gate` runs a zero-LLM bash check and only wakes the Improver's LLM turn when a done-but-unverified project exists — so it too costs nothing on idle ticks. External/destructive improvement steps (git push, sends, spend, credentials) stay gated for owner approval. A **Verified Note Deleter** (also gate-driven) then retires `verified` notes — snapshotting each first, promoting any `promote: pin` note — via a deterministic, non-blocking, claim-aware script.

Resolution: once `done_when` is met, the neuron's **Daily Note Review** cron (06:00 UTC, installed by this skill) deletes or promotes the note — covering *all* note types, including `task_bound` notes and projects finished out-of-band, plus `stale_after` garbage collection. It is claim-aware (skips freshly-claimed notes). See [`references/architecture.md`](references/architecture.md) for the full spec.

### Behavior Promotion (skill / hook / cron)

`skill_extract.py` runs automatically from three sources and distills reusable procedures into candidates under `kb/memory_neuron/skill_candidates/<slug>/`. At **convergence ≥ 3**, the candidate is **classified by surface** and routed to the right place — not always a skill:

| The converged pattern… | …is promoted as | How |
| ---------------------- | --------------- | --- |
| on-demand procedure (a how-to, a checklist) | **skill** | **auto-written** to `skills/<slug>/SKILL.md` — a skill is a passive `.md`, safe |
| reacts to a gateway event ("every time a message comes in", "on /reset", "at session start") | **hook** | **staged** to `kb/memory_neuron/hook_candidates/<slug>/PROPOSAL.json` |
| runs on a schedule ("every morning", "every 6 hours", "daily") | **cron** | **staged** to `kb/memory_neuron/cron_candidates/<slug>/PROPOSAL.json` |

The surface classifier uses the **same discriminator logic as dinomem-base `route.py`** (schedule signal → cron, event signal → hook, else → skill). There is **no root-file promotion** — that's knowledge/persistent promotion, already handled by `memory_promote.py`.

**Why skills auto-write but hooks/crons only stage** (OpenClaw runtime surfaces; other harnesses stage the equivalent for their scheduler/hook system): a skill is a passive markdown file. A hook or cron is **runtime-mutating** — it edits `openclaw.json` and actually *runs*. Neuron never auto-installs those. Each staged proposal carries the **exact dinomem-base `hook_tool`/`cron_tool` command** to run (with `--confirmed`) after a human reviews it. This mirrors neuron's existing safety-gate philosophy: local/passive work proceeds unattended, runtime-mutating work pauses for approval.

**Pre-stage safety validation (`promotion_safety.py`).** A confirm prompt isn't enough on its own — a bad hook can break the agent in ways that aren't obvious at a glance. So before a hook/cron proposal is ever staged, it runs a validator grounded in OpenClaw's actual runtime behavior. A **blocker** means the proposal is *rejected, never staged* (`status: rejected_unsafe`); a **warning** stages but is surfaced at confirm time. Hooks get the heavy checks because hooks are where an agent actually breaks:

| Check | Why it matters | Result |
| ----- | -------------- | ------ |
| **Self-trigger loop** — sends/pushes a message on a loop-prone event (`message:received`, `message:sent`, `command:*`) | `message:sent` fires on *every* outbound; a hook that sends here re-triggers itself. Internal hooks are react-only and OpenClaw does **not** break self-loops. | **blocker** |
| **Silent-dead event** — event isn't one of OpenClaw's 16 emitted events or a family listener | A typo'd event name leaves the hook silently dead (only a log warning). | **blocker** |
| **Silent no-op push** — pushes `event.messages` on a non-replyable surface | Pushed messages are delivered only on `command:new/reset` + compaction; anywhere else they're silently ignored. | warning |
| **Pipeline stall** — heavy/blocking work in the handler | Hooks run *during* command processing; a slow handler stalls every command. | warning |

**Crons get lighter checks** — and deliberately so. OpenClaw's cron already ships strong native guardrails (retry backoff, `maxConcurrentRuns`, per-run timeouts, top-of-hour staggering, dead-endpoint skip), and the base `cron_tool` already refuses an unconditional recurring model-turn without `--confirmed`. So the validator only surfaces the one thing a human must consciously accept: a recurring job that wakes a reasoning model on every fire burns tokens — prefer a deterministic `--command` or a `--gate` (LLM only on a real hit). Nothing here blocks; cron's native safety net plus the confirm gate is the real protection.

**Cross-repo dedup (`promotion_dedup.py`).** Neuron installs *on top of* dinomem-base. Base's `hook_tool`/`cron_tool` block same-**name** collisions inside their own repo — but neuron promotes with its **own slug** for a behavior base may already have installed under a *different* name. Base's name check passes, and a **duplicate hook/cron installs — firing twice** (double reply, double cron). So before neuron stages a hook/cron proposal it runs a dedup gate that checks two things:

- **Live runtime state** — queries `openclaw hooks list --json` / `openclaw cron list --json` (the *same* source base's tools read) and matches in **four tiers**, strongest first: **(1) name** (exact/substring), **(2) structural signature** — same hook *event* (or same cron *schedule*) **AND** a shared *action-kind*, **(3) fuzzy behavior** (string similarity ≥ 0.72, script-gated) for records with no clean event/schedule field, **(4) multilingual semantic** (embedding cosine ≥ 0.82) as the cross-language catch. The structural tier is the tight one: two hooks on `message:received` that both *log* are a duplicate; two on `message:received` where one logs and one snapshots are **not** (same trigger, different action — no false-block). If an installed hook/cron matches on any tier, the proposal is **skipped** (`status: skipped_duplicate`, with the tier recorded), never staged — no double-fire.

  **Why this works in any language.** Neuron users describe behavior in *their own* language (Indonesian, Spanish, Chinese …), so the dedup deliberately leans on signals that **aren't** prose: (a) the hook **event** and cron **schedule** are machine tokens — `message:received`, `0 3 * * *` — identical in every language; (b) the **action-kind** is read from **code/API tokens in the generated payload** (`sendMessage(`, `fs.appendFile(`, `unlink(`) rather than the description's words — code is language-neutral, so "balas pengirim" and "reply to sender" resolve to the *same* `send` kind when they compile to the same call. The English **prose keyword list is only a last-ditch fallback** when a record carries no code, and the **fuzzy tier is script-gated** — it never compares across writing systems (Latin vs CJK vs Cyrillic), because cross-language string similarity is noise. And for the case where two *descriptions* are the only signal but they're in **different languages**, the **multilingual semantic tier** closes it: it reuses neuron's own `intfloat/multilingual-e5-small` model (already shipped for docs/session search — no new dependency) to embed both descriptions and compare by meaning, so "kirim pesan sambutan saat sesi dimulai" and "send a welcome message when a session starts" match at cosine 0.85 even with zero shared words. This tier is **optional and abstains cleanly** if the embedding stack isn't installed — it only ever *adds* recall, never removes the safe degradation path. Worst case (non-Latin script, no code, no embedding model): dedup still catches the real double-fire via the structural signature; only tiebreaker precision softens — never the core protection.
- **Already staged/confirmed** — if neuron staged (or you confirmed) this same proposal in a prior cycle, it isn't re-stamped. A confirmed hook stops reappearing in `--status` as "awaiting confirmation" every promotion run.

The gate degrades **open** (if the live query is unavailable it relies on the human confirm step as the final backstop) — deduplication prevents clutter and double-fire, but the confirm gate is still the last line.

**Trigger sources** (`skill_extract.py`):

- **Source 1 — completed projects**: fires when a project note flips `status: done`
- **Source 2 — L3 clusters**: fires after memory synthesis; procedural clusters (size ≥ 3, action-verb pattern) become candidates
- **Source 3 — PERSISTENT.md**: fires after L4 promotion; best-practice insights ("always X", "prefer X over Y") become low-confidence candidates

**Modes:**

- **Status** (`--status`) — lists routed candidates (skill/hook/cron) and any staged hook/cron proposals awaiting confirmation, with their apply commands.
- **Review mode** (`--review <slug>`) — re-extracts from the source note and overwrites an existing skill; used when a skill is flagged as stale or broken.
- **Prune mode** (`--prune`) — deletes zero-convergence candidates older than 60 days (and orphaned hook/cron proposal dirs).
- **Safety scan** flags any step containing destructive keywords (delete, rm, truncate, etc.) with an inline ⚠️ warning in the generated SKILL.md.

### Session deep recall

When `memory_search` returns thin or uncertain results for recent context, `session_search.py` searches the raw archived session transcripts (21-day window) for the exact exchange — sharper, more detailed recall than the memory summary alone. Used only when the memory summary is insufficient, not every turn.

---

## How do I know it's working?

```bash
# Run first graph build manually
python3 ~/.openclaw/workspace-myagent/procedures/memory_graph.py
# → Wrote kb/memory_neuron/l2_graph/memory_graph.json

# Run first synthesis
python3 ~/.openclaw/workspace-myagent/procedures/memory_synthesis.py
# → Wrote SYNTHESIS.md + insight_history.jsonl

# Check crons are registered
crontab -l | grep memory_graph
crontab -l | grep memory_synthesis
crontab -l | grep memory_promote
```

After the first full week, check `topics/PERSISTENT_AUTO.md` — promoted insights will appear there.

### Verify it actually works — on demand

Neuron adds a deeper introspection layer on top of base's audit/undo. When you (or the agent) want to check *why* a memory exists and what state it's in — not just that it changed:

```bash
# WHY IS THIS MEMORY HERE? — joins lifecycle state + retrieval history
# (when it was recalled, at what rank/score) + promotion evidence into one trace.
# Promotion confidence is calibrated against an outcome ledger.
python3 procedures/explain_memory.py --file memory/<some_memory>.md

# LIFECYCLE STATE — where a fact/insight sits in its FSM (active/decayed/superseded…)
python3 procedures/lifecycle_state.py
```

- **Explainable, not asserted.** `explain_memory.py` makes every promoted memory *auditable*: why it's here, when it was used, how confident (and calibrated) that confidence is. Deterministic, read-only.
- **Prove recall quality (citable).** For a hard number on the same benchmarks the papers use, run the neuron harness — it measures the *full* neuron stack (hybrid_recall: memory + graph + session legs) with the official scorer, in an isolated throwaway workspace (your real memory is never touched). Same two public datasets as base via `--dataset`: **LongMemEval-S** (default, ~500 long-haystack Q) and **LoCoMo** (`--dataset locomo`, ~1,986 Q over long multi-session conversations). Same protocol as base's harness, richer recall legs.
- **Prove the neuron mechanisms actually earn their keep — one command.** LongMemEval measures recall; it does *not* show that neuron's L2/L3/L4 machinery (graph, synthesis, contradiction, confidence, promotion) is what creates the advantage. The full evaluation program does, and it runs from a single front door in base's [`benchmark/`](https://github.com/02-dino/dinomem/tree/main/benchmark):

```bash
# Whole plan, free, nothing touched:
python3 benchmark/run_all.py --source . --dry-run

# Full 3-arm comparison (rag floor vs base vs neuron) with the neuron overlay:
python3 benchmark/run_all.py --source . \
    --answer-model gpt-4o-mini --judge-model gpt-4o \
    --overlay-cmd 'bash <neuron>/scripts/install.sh --workspace {ws} --agent-id lab --agree --no-cron --no-auto-base'
```

  It runs every phase in order and ends with **Phase 5b — feature ablation**: it re-runs each targeted phase with one neuron stage *removed at a time* (`drive_neuron.py --skip-stage`) and reports the metric delta, so you get a causal table — *this* mechanism is worth *this many* points on *that* axis. That's the honest "how I know the neuron layer works, not just that it's present" proof. The unified scorecard puts every number next to its cost/latency/storage; `--dry-run`/`--estimate-only` never spend.

> Base ships the transparent+reversible layer (`_memory_diff.py` audit log with byte-exact `restore_ref` undo, `weekly_stats.py` counts). Neuron adds the *explainable* layer on top.

---

## Cron schedule (OpenClaw host; other harnesses: adapter `schedules.md`)

On OpenClaw these lanes are registered by the installer. On every non-OpenClaw harness, the same judgment jobs (advancer/improver/deleter/daily review) run from host-side crontab/systemd on the workspace host — never ephemeral harness timers — per each adapter's `schedules.md`.

| Time | Script | What runs |
|------|--------|-----------|
| Every 15 min | `auto_session_reset.py` | (dinomem base) session archive + extraction |
| Daily 3:00 UTC | `memory_graph.py` | L2 — Relationship Discovery (graph rebuild) |
| Daily 3:30 UTC | `memory_synthesis.py` + `contradiction_check.py` | L3 — Pattern Synthesis + contradiction check |
| Daily 4:00 UTC | `docs_ingest.py` | Re-ingest new/changed docs |
| Daily 4:15 UTC | `code_graph.py` (`code_graph_refresh`) | Re-index code structure (git-incremental, ZERO-LLM) so `code_query` stays current |
| Every 15 min | **Project Cron Gate** (OpenClaw **command** cron) | Zero-LLM dispatcher: runs the three bash pre-gates and force-runs Advancer/Improver/Deleter **only** when there's real work — $0 LLM on idle ticks |
| gate-driven | Project Advancer (OpenClaw cron, self-schedule disabled) | Auto-advance `type: project` notes one step/run, unattended; only fires when the gate finds an `in_progress` note; state-change-only announcements |
| gate-driven | Project Improver (OpenClaw cron, self-schedule disabled) | Self-improving closer: review a completed-but-unverified project, make a behavior-preserving improvement (or confirm none needed), validate, stamp `verified`; only fires when the gate finds a done-unverified project; external steps gated |
| gate-driven | Verified Note Deleter (OpenClaw cron, self-schedule disabled) | Deterministic janitor: delete notes tagged `verified: true` (snapshot first, `promote: pin` support, non-blocking lock, claim-aware); only fires when the gate finds a `verified` note |
| Daily 6:00 UTC | Daily Note Review (OpenClaw cron) | General note janitor: retire `task_bound` notes whose `done_when` is met, projects finished out-of-band, and abandoned notes past `stale_after`; claim-aware |
| Weekly Sun 4:00 UTC | `memory_promote.py` + `generate_topic_index.py` | L4 — Knowledge Promotion + MEMORY.md enrichment; triggers `skill_extract.py` after each run |
| On project completion / L3 / L4 | `skill_extract.py` | Behavior Promotion — distills reusable patterns from completed projects, L3 clusters, and PERSISTENT.md best practices; at convergence ≥ 3, routes each to its surface (skill auto-written; hook/cron staged for confirmation) |

---

## Autonomy defaults

Routine memory operations run and apply on their own; no owner touch is
needed. Approval is reserved for consequential or runtime-mutating actions.

| Operation | Default | Safety gates |
|---|---|---|
| Graph build, synthesis, contradiction check, promotion, topic index, ingest, code-graph refresh | Auto (scheduled) | Convergence/confidence/recurrence gates, probation + decay, contradiction blocking with automatic re-evaluation, rate limits, audit logs, git-reversible |
| Behavior promotion to a skill | Auto-written | Convergence ≥ 3, dedupe |
| Behavior promotion to a hook or cron | Staged for owner confirmation | Runtime-mutating + recurring cost; safety validation and cross-repo dedupe run before staging |
| Project advancer / improver | Auto, gate-driven | Claim-aware; destructive, external, sending, spending, and credential steps pause for approval |
| Verified-note deleter, daily note review, ideator critique | Auto | Snapshot before retire, claim-aware, `done_when`/`stale_after` checks |
| Base self-improvement memory/skill/root + skill archives | Auto-apply (`DINOMEM_AUTO_APPLY=1`, cap `DINOMEM_AUTO_APPLY_MAX=5`) | Leaf-writer guards, no-overwrite dedupe, audit log; `DINOMEM_AUTO_APPLY=0` is proposal-only |

---

## Compatibility

| Potential clash | What happens | How to avoid |
|----------------|-------------|-------------|
| dinomem base not installed | install.sh warns and continues | Install dinomem first |
| Existing `kb/memory_neuron/` | Preserved — not overwritten | Nothing, safe |
| Existing `kb/vector_db_docs/` | Neuron RAG will write to this path | Back up first if it belongs to another system |
| Existing `kb/data_store/` | Neuron structured-data will write `data.duckdb` + `catalog.json` here | Back up first if it belongs to another system |
| Existing `rag_long_docs` in AGENTS.md | Block appended — potential duplicate | Remove duplicate manually after install |
| Existing `MEMORY.md` with content | Will be **rewritten** by `generate_topic_index.py` on first weekly run | Raw `memory/*.md` files untouched — index rebuilt from them |

---

## Install options (OpenClaw path; adapter flags in each adapter README)

`--harness openclaw|muse|claude-code|codex|cursor|hermes|openai-agents-sdk|generic|auto` selects the harness (no flag = OpenClaw; `chatgpt` is remote-only and fails closed with a pointer). The flags below are the OpenClaw installer's.

| Flag | Default | Description |
|------|---------|-------------|
| `--workspace DIR` | `$OPENCLAW_WORKSPACE` or `~/.openclaw/workspace` | Path to agent workspace |
| `--agent-id ID` | Detected from workspace name | OpenClaw agent ID |
| `--no-cron` | — | Skip crontab registration |
| `--repair-cron` | — | **Idempotent "just fix the crons" mode.** Skips every heavy/one-time phase and jumps straight to registering the note-lifecycle crons (Advancer / Improver / Verified Note Deleter / Note Cron Gate) + self-check. Safe to re-run any time a prior install left a lane unregistered. |
| `--force` | — | Overwrite existing scripts |
| `--with-principles` | — | Copy the optional starter `principles/` set into `<workspace>/principles/` (copy-if-absent; never overwrites edits) |

---

## What gets installed

```
<workspace>/
├── procedures/
│   ├── memory_graph.py         # L2 — daily similarity graph
│   ├── memory_synthesis.py     # L3 — emergent insight synthesis
│   ├── memory_promote.py       # L4 — durable insight promotion
│   ├── contradiction_check.py  # L3 — contradiction detection
│   ├── generate_topic_index.py # L4 — topic index + MEMORY.md enrichment
│   ├── docs_ingest.py          # RAG — ingest long docs
│   ├── code_graph.py           # Code-structure graph — ZERO-LLM AST indexer (tree-sitter, git-incremental)
│   ├── brain_viz.py            # Brain visualization — memory graph -> one self-contained HTML (--redact for shareable)
│   ├── data_register.py        # Structured data — register csv/json/parquet into the DuckDB store + catalog
│   ├── skill_extract.py        # Behavior Promotion — distill patterns from projects/L3/PERSISTENT.md; route to skill (auto) / hook / cron (staged)
│   └── run_log.py              # Per-run audit trail — append-only JSONL log for all cron scripts
├── tools/
│   ├── docs_search.py          # RAG — semantic search over long docs (HyDE query expansion enabled by default)
│   ├── code_query.py           # Code-structure graph — explain / path / query over the code graph (file:line, ZERO-LLM)
│   ├── data_query.py           # Structured data — read-only exact SQL over the DuckDB store (SELECT-only)
│   └── cache_utils.py          # Shared cache utility
├── scripts/
│   ├── check_projects.sh       # zero-LLM pre-gate for Project Advancer (any in_progress project?)
│   ├── check_improvable.sh     # zero-LLM pre-gate for Project Improver (any done-unverified project?)
│   ├── check_deletable.sh      # zero-LLM pre-gate for Verified Note Deleter (any verified:true note?)
│   │   # cron_gate.sh (the ONE Note Cron Gate dispatcher, all lanes) and the Stall Rescuer
│   │   # (check_stalls.sh + stall_watch.py + its cron) ship from dinomem BASE, which the
│   │   # neuron installer always installs/updates first. Neuron ships no copy of them.
│   └── resolve_done_notes.py   # deterministic verified-note deleter (snapshot + promote + claim-aware lock)
├── topics/
│   ├── INDEX.md                # Auto-generated topic tree (do not edit)
│   ├── PERSISTENT.md           # Manually curated persistent topics
│   └── PERSISTENT_AUTO.md      # Auto-promoted by memory_promote.py (do not edit)
├── memory/
│   └── _permanent.md           # Promoted permanent lessons (do not edit)
├── principles/                 # Optional (--with-principles): starter principles, INDEX.md is link-only
├── docs/                       # Long documents for RAG (you add files here)
└── kb/
    ├── memory_neuron/          # memory store — L2/L3/L4 synthesis artifacts
    │   ├── l2_graph/
    │   ├── l3_synthesis/
    │   └── l4_promoted/
    ├── vector_db_docs/         # long-docs store — RAG embeddings (separate from memory)
    ├── code_graph/             # code-structure store — AST graph (separate from memory)
    └── data_store/             # structured-data store — data.duckdb + catalog.json (separate from memory)
```

**Separate stores, one router.** Each retrieval kind lives in its own store and the agent auto-detects which to use from the request shape — so **memory is never polluted** by rows or long documents: structured/tabular data → `kb/data_store/data.duckdb` (exact SQL, with optional per-prose-column semantic rank riding along), long documents → `kb/vector_db_docs/` (semantic), and memory → native memory files. Row/count/range/aggregate questions route to `data_query`, passage/"like this" to `docs_search`, and facts/preferences to memory.

---

## Troubleshooting

**`memory_graph.py` fails with "DB not found"**
```bash
ls ~/.openclaw/memory/<agent-id>.sqlite
# If missing: run dinomem base first
python3 <workspace>/procedures/auto_session_reset.py
```

**`memory_synthesis.py` fails with "graph not found"**
```bash
python3 <workspace>/procedures/memory_graph.py  # run L2 first
python3 <workspace>/procedures/memory_synthesis.py
```

**Nothing in `topics/PERSISTENT_AUTO.md` after a week**
```bash
cat <workspace>/kb/memory_neuron/l3_synthesis/insight_history.jsonl | wc -l
# If 0: run synthesis manually
python3 <workspace>/procedures/memory_synthesis.py
tail -50 <workspace>/logs/memory_promote.log
```

**`docs_search.py` returns no results**
```bash
python3 <workspace>/tools/docs_search.py --list
python3 <workspace>/procedures/docs_ingest.py
tail -50 <workspace>/logs/docs_ingest.log
```

**Cron not running / note-lifecycle crons missing (Advancer / Improver / Deleter / Note Cron Gate)**
```bash
crontab -l | grep memory_graph
openclaw cron list --json | grep -iE "Project Advancer|Project Improver|Verified Note Deleter|Note Cron Gate"
# If any lane is missing, run the fast idempotent cron-only repair (no re-copy, no Docker):
bash dinomem-neuron/scripts/install.sh --workspace <workspace> --agent-id <id> --repair-cron
```
> The installer **auto-verifies its required crons and self-repairs** on a normal run. `--repair-cron` is the manual escape hatch. If lanes keep failing, your gateway may reject **command-kind** crons — grant `operator.admin` and re-run. Re-running base+neuron is also safe: a **same-name dedup sweep** guarantees exactly one of each lane (no duplicates on update).

---

## FAQ

**How long until I see results?**
L2 graph: next morning. L3 synthesis: a few days (needs memory clusters to form). L4 promotion: 1–2 weeks (insights must pass multi-signal evaluation across synthesis runs).

**Does it modify my existing memory files?**
No. L2/L3/L4 write to `kb/memory_neuron/` only. `memory_promote.py` appends to `_permanent.md` and `PERSISTENT_AUTO.md`. `generate_topic_index.py` overwrites `MEMORY.md` and `topics/INDEX.md` — both are auto-generated, not your raw memory files.

**What happens if synthesis finds a contradiction?**
Blocking contradictions → insight blocked, queued in `contradiction_queue.jsonl`. Warnings → promoted but flagged. Both logged to `contradiction_log.jsonl`. Blocked insights are re-evaluated automatically when old insights decay. You can also trigger manually: `python3 procedures/contradiction_check.py --re-evaluate`.

**Can I use RAG without L2/L3/L4?**
Yes — RAG is fully independent. Just tell your agent — it handles ingestion and search automatically.

**How much extra disk space?**
Graph JSON: small. Synthesis files: minimal text. Docs vector DB: ~1–2MB per 1000 chunks.

**Does it work with any agent harness?**
Adapters exist for OpenClaw and Muse (live-tested), Claude Code, Codex, Cursor, Hermes, and the OpenAI Agents SDK (installer-tested), and generic for any other shell-capable agent; ChatGPT connects through a remote API/MCP bridge. Anything else can implement the [adapter spec](docs/HARNESS.md). No agent-specific logic in core.

---

## Update

OpenClaw:
```bash
bash dinomem-neuron/scripts/update.sh --workspace ~/.openclaw/workspace-myagent
```
Non-OpenClaw harnesses: pull the repo and re-run your adapter install (idempotent), or `bash scripts/update.sh --harness <harness> ...`.

## Uninstall

OpenClaw:
```bash
bash dinomem-neuron/scripts/uninstall.sh --workspace ~/.openclaw/workspace-myagent
```
Any adapter: `bash scripts/uninstall.sh --harness <harness> --target <dir>`
(or `bash adapters/<harness>/uninstall.sh` directly). Adapter uninstalls
remove skills/config/instruction block only, never workspace data.

The OpenClaw uninstall removes neuron cron jobs only. dinomem base config is untouched.

Optional flags:
- `--purge` — also remove installed scripts
- `--purge-data` — delete `kb/memory_neuron/`, `topics/`, `kb/vector_db_docs/` (memory is preserved)
- `--purge-memory` — ⚠️ permanently delete `memory/_permanent.md` (requires typing `wipe memory` to confirm)

---

## License

MIT — see [LICENSE](LICENSE)

---

Made with 🦖 by [@02-dino](https://github.com/02-dino)
