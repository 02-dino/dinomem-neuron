---
name: retrieval-routing
description: Route a recall question to the right store from OpenAI Agents SDK: harness native memory, dinomem archive, hybrid recall, docs RAG, structured SQL, or code graph. Read when deciding where to search for prior context.
---

# Retrieval routing (OpenAI Agents SDK)

## Workspace access

Read `../dinomem-neuron-openai-agents-sdk/config.json` first (sibling of this skill
in your skills directory; if your harness copies skills elsewhere, find the
`dinomem-neuron-openai-agents-sdk/config.json` the installer wrote). It records
`mode` (`local` or `remote`) and `workspace` (a local path, or
`user@host:/absolute/path` for SSH). Run workspace commands directly for
local mode; for remote mode run them over SSH on that host, in that
directory. Never hardcode a workspace path from memory — the config is the
source of truth. Secrets stay on the workspace host; never copy them here.

| Question shape | Store |
|---|---|
| Curated fact/preference about the user | Harness native memory search (if any) |
| Prior decision/project state | Open notes + workspace `memory/` |
| Fuzzy theme / "what did we conclude about X" | `tools/hybrid_recall.py` (archive legs) |
| Exact string, ID, ticker, filename | Exact search in workspace first |
| Long-document passage | `tools/docs_search.py` (RAG) |
| Archived conversation | `tools/session_search.py` |
| Rows/counts/aggregates | `tools/data_query.py` (exact SQL) |
| What code touches what | `tools/code_query.py` (graph) |

Exact CLI forms and interpreter notes live in the `neuron-tools` skill.

Never claim absence from one store or one search. State which store
answered and its timestamp/coverage limits.
