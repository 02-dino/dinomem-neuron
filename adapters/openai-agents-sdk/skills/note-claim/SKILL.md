---
name: note-claim
description: Claim and release dinomem notes safely from OpenAI Agents SDK so scheduled jobs and interactive sessions never edit the same note concurrently. Read before editing a shared _note_ file.
---

# Note claim (OpenAI Agents SDK)

## Workspace access

Read `../dinomem-neuron-openai-agents-sdk/config.json` first (sibling of this skill
in your skills directory; if your harness copies skills elsewhere, find the
`dinomem-neuron-openai-agents-sdk/config.json` the installer wrote). It records
`mode` (`local` or `remote`) and `workspace` (a local path, or
`user@host:/absolute/path` for SSH). Run workspace commands directly for
local mode; for remote mode run them over SSH on that host, in that
directory. Never hardcode a workspace path from memory — the config is the
source of truth. Secrets stay on the workspace host; never copy them here.

Use the workspace claim tool in the configured workspace, local or over
SSH (note path is relative to the workspace):

- `bash scripts/claim_note.sh claim <note> <claimant>` — take/refresh if
  free, already yours, or stale; exit 3 if freshly held by someone else.
- `bash scripts/claim_note.sh refresh <note> <claimant>` — bump
  `claimed_at` (must already be yours).
- `bash scripts/claim_note.sh release <note>` — clear the claim.
- `bash scripts/claim_note.sh check <note>` — exit 0 free/stale, exit 3
  if freshly held; prints the holder.

Claim before editing a note any scheduled job may touch; if the claim is
held, read-only until it clears or goes stale (30 min). Always release on
completion or abandonment. Never delete a claim you do not own to force
progress.
