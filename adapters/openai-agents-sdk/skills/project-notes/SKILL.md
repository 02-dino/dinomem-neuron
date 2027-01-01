---
name: project-notes
description: Run multi-step projects as dinomem _note_ project files from OpenAI Agents SDK: resume_state, claiming, done_when, and state-change-only reporting. Read when starting or resuming a multi-step build.
---

# Project notes (OpenAI Agents SDK)

## Workspace access

Read `../dinomem-neuron-openai-agents-sdk/config.json` first (sibling of this skill
in your skills directory; if your harness copies skills elsewhere, find the
`dinomem-neuron-openai-agents-sdk/config.json` the installer wrote). It records
`mode` (`local` or `remote`) and `workspace` (a local path, or
`user@host:/absolute/path` for SSH). Run workspace commands directly for
local mode; for remote mode run them over SSH on that host, in that
directory. Never hardcode a workspace path from memory — the config is the
source of truth. Secrets stay on the workspace host; never copy them here.

- One `_note_project_<slug>.md` per project in workspace `memory/`, with
  `resume_state` kept current enough that a cold session can continue
  without restarting finished work.
- Read the note before resuming; claim it before editing if a scheduled
  job (advancer/improver) could touch it; release the claim when done.
- `done_when` must be checkable; `stale_after` set honestly.
- Report progress only on real state change; silence when nothing changed.
- Judgment jobs (advancer/improver/deleter/daily review) keep host-side
  triggers on the workspace host (host crontab/systemd, never ephemeral
  harness timers) with your agent supervising over SSH; run one active equivalent at a time: compare outputs before
  switching, and disable the replaced equivalent when switching.
- If workspace `principles/INDEX.md` exists, read it and the linked
  principles fresh when planning or reviewing a project, and ground the
  plan/review in them; absent = no principles layer.
