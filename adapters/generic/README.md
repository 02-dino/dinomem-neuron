# dinomem-neuron on any shell-capable agent (generic adapter)

Adapter for any other shell-capable agent (see
[docs/HARNESS.md](../../docs/HARNESS.md)): harness-neutral wrapper skills,
config, and an instruction-file block that let any agent that can run shell
commands operate an existing dinomem-neuron workspace, local or remote over
SSH, while the memory data plane (archive, indexes, embedding services,
bulk jobs) stays where it already runs. Claude Code, Codex, Cursor, Hermes,
and the OpenAI Agents SDK have their own native adapters; this generic
adapter is for every other shell-capable harness.

## Prerequisites

- An existing dinomem-neuron workspace (standard `memory/` layout), local or
  on an SSH host.
- The dinomem **base** generic adapter installed first (neuron extends base);
  the installer warns if no base adapter/config is found.
- An agent harness that reads an instruction file (default `AGENTS.md`) and
  can run shell commands. Skills are plain `SKILL.md` files — point your
  harness at the skills directory, or copy them where it expects skills.

## Install

```bash
# Generic harness, workspace on an SSH host, install into the current project
bash scripts/install.sh --harness generic --remote user@host:/path/to/workspace --target .

# Generic harness, local workspace, custom skills dir + instruction file
bash adapters/generic/install.sh --workspace /path/to/workspace \
  --target /path/to/project --skills-dir .agent/skills --instructions CLAUDE.md
```

Flags: `--workspace PATH` or `--remote user@host:PATH`, `--target DIR`
(default `$PWD`), `--skills-dir DIR` (default `<target>/skills`),
`--instructions FILE` (default `AGENTS.md`, relative to target),
`--dry-run`, `--with-principles` (optional starter
`principles/` set copied into the workspace, copy-if-absent), `--force`. Idempotent; backs up the instruction file before
writing its marker-bounded block. `--harness auto` never selects generic —
generic is always explicit.

## Verify / uninstall

```bash
bash adapters/generic/verify.sh --target /path/to/project
bash adapters/generic/uninstall.sh --target /path/to/project [--dry-run]
```

Pass the same `--skills-dir`/`--instructions` you installed with if you
customized them (verify/uninstall also read them back from config).
Uninstall removes the wrapper skills, config, and instruction block; it
never touches workspace data or `MEMORY.md`. Verify honors
`DINOMEM_SSH_OPTS` for non-default SSH identity/known-hosts setups.

## What gets installed

- Wrapper skills in the skills dir: `neuron-tools`, `retrieval-routing`,
  `project-notes`, `note-claim`, `dinomem-debug`, `synthesize-from-doc`.
- Config at `<skills-dir>/dinomem-neuron-generic/config.json` (mode,
  workspace, target, skills dir, instruction file, version) — skills read
  it; no hardcoded paths.
- `schedules.md` next to the config: judgment jobs to schedule on the
  workspace host. The installer creates no cron jobs or timers.
- A marker-bounded block in the instruction file (replaced in place).

## Non-goals

No Docker or TEI install. No harness config patching. Compaction-model
config is an optional, harness-dependent capability (see
[docs/HARNESS.md](../../docs/HARNESS.md#optional-capabilities)): if your
harness exposes one, declare it; otherwise compaction is runtime-managed
and bulk model routing stays on the workspace host. No `MEMORY.md`
rewrite — if your harness owns a curated memory file, it stays yours. No
cron/timer creation. Bulk extraction/review/synthesis stays on the
workspace host; this adapter is the operator surface, not a second data
plane.
