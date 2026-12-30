---
name: synthesize-from-doc
description: Synthesize a long document into dinomem memory from OpenAI Agents SDK without polluting curated memory: extract claims, dedup against existing notes, pin only durable conclusions. Read when asked to learn/ingest a document.
---

# Synthesize from doc (OpenAI Agents SDK)

## Workspace access

Read `../dinomem-neuron-openai-agents-sdk/config.json` first (sibling of this skill
in your skills directory; if your harness copies skills elsewhere, find the
`dinomem-neuron-openai-agents-sdk/config.json` the installer wrote). It records
`mode` (`local` or `remote`) and `workspace` (a local path, or
`user@host:/absolute/path` for SSH). Run workspace commands directly for
local mode; for remote mode run them over SSH on that host, in that
directory. Never hardcode a workspace path from memory — the config is the
source of truth. Secrets stay on the workspace host; never copy them here.

- Ingest long documents through the workspace docs pipeline (RAG store),
  not by pasting them into memory files:
  `python3 procedures/docs_ingest.py [--file PATH] [--dry-run] [--skip-entity-extraction]`
  (plain-`python3` tool; over SSH pin the full interpreter path — see the
  `neuron-tools` skill).
- Extract durable conclusions as pins/notes only after dedup against
  existing memory; link back to the source document.
- Curated user facts still go to your harness's native memory (if it has one); document claims are
  attributed claims, not facts, until verified.
- Use parallel workers/subagents for extraction on large documents if your
  harness supports them; merge and
  dedup in the main session before writing anything.
