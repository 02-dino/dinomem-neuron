---
name: note-claim
description: Claim and release dinomem notes safely from Muse so scheduled jobs and interactive sessions never edit the same note concurrently. Read before editing a shared _note_ file.
---

# Note claim (Muse)

## Workspace access

Read `~/workspace/custom-skills/dinomem-neuron-muse/config.json` first. It records
`mode` (`local` or `remote`) and `workspace` (a local path, or
`user@host:/absolute/path` for SSH). Run workspace commands directly for
local mode; for remote mode run them over SSH on that host, in that
directory. Never hardcode a workspace path from memory — the config is the
source of truth. Secrets stay on the workspace host; never copy them here.

Use the workspace claim tooling (`scripts/claim_note.sh` and friends) in
the configured workspace, local or over SSH. Claim before editing a note
any scheduled job may touch; if the claim is held, read-only until it
clears or goes stale per repo rules. Always release on completion or
abandonment. Never delete a claim you do not own to force progress.
