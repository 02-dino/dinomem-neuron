---
name: dinomem-debug
description: Diagnose dinomem/neuron memory problems from Muse: missing recall, stale index, failed extraction, claim stalls. Read when memory behavior looks wrong; check the first-class tool before concluding data is absent.
---

# dinomem debug (Muse)

## Workspace access

Read `~/workspace/custom-skills/dinomem-neuron-muse/config.json` first. It records
`mode` (`local` or `remote`) and `workspace` (a local path, or
`user@host:/absolute/path` for SSH). Run workspace commands directly for
local mode; for remote mode run them over SSH on that host, in that
directory. Never hardcode a workspace path from memory — the config is the
source of truth. Secrets stay on the workspace host; never copy them here.

1. Verify the adapter: `bash adapters/muse/verify.sh` from the repo clone.
2. Check the workspace host jobs (extraction/review/graph) last-run status
   before blaming recall; a stale index looks exactly like missing memory.
3. Confirm the embedding/rerank services on the workspace host are healthy;
   the Muse adapter runs none of them locally.
4. Search exact strings before fuzzy recall to separate "not stored" from
   "not retrieved".
5. Never hand-edit generated indexes or MEMORY.md to fix recall; fix the
   source note and let the pipeline rebuild.
