---
name: dinomem-debug
description: Diagnose dinomem/neuron memory problems from OpenAI Agents SDK: missing recall, stale index, failed extraction, claim stalls. Read when memory behavior looks wrong; check the first-class tool before concluding data is absent.
---

# dinomem debug (OpenAI Agents SDK)

## Workspace access

Read `../dinomem-neuron-openai-agents-sdk/config.json` first (sibling of this skill
in your skills directory; if your harness copies skills elsewhere, find the
`dinomem-neuron-openai-agents-sdk/config.json` the installer wrote). It records
`mode` (`local` or `remote`) and `workspace` (a local path, or
`user@host:/absolute/path` for SSH). Run workspace commands directly for
local mode; for remote mode run them over SSH on that host, in that
directory. Never hardcode a workspace path from memory — the config is the
source of truth. Secrets stay on the workspace host; never copy them here.

1. Verify the adapter: `bash adapters/openai-agents-sdk/verify.sh --target <target>`
   from the repo clone (add `--skills-dir`/`--instructions` if customized).
2. Check the workspace host jobs (extraction/review/graph) last-run status
   before blaming recall; a stale index looks exactly like missing memory.
3. Confirm the embedding/rerank services on the workspace host are healthy;
   this adapter runs none of them locally.
4. Search exact strings before fuzzy recall to separate "not stored" from
   "not retrieved".
5. Never hand-edit generated indexes or MEMORY.md to fix recall; fix the
   source note and let the pipeline rebuild.
