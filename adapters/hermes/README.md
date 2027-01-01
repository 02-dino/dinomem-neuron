# dinomem-neuron on Hermes

Native adapter (see [docs/HARNESS.md](../../docs/HARNESS.md)):
wrapper skills, config, and a marker-bounded instruction block that let
Hermes operate an existing dinomem-neuron workspace — local, or
remote over SSH — while the memory data plane (archive, indexes, embedding
services, bulk jobs) stays where it already runs.

**Verification status:** installer-tested (temp-dir install / verify /
idempotent re-install / uninstall in `test/harness_adapters_test.sh`).
Unlike OpenClaw and Muse, this adapter has not been live-certified inside
a running Hermes session by the maintainers — reports welcome.

## Prerequisites

- An existing dinomem-neuron workspace (standard `memory/` layout), local or
  on an SSH host.
- The dinomem **base** Hermes adapter installed first (neuron
  extends base); the installer warns if no base adapter/config is found.

## Install

```bash
bash scripts/install.sh --harness hermes --remote user@host:/path/to/workspace --target .
# local workspace:  --workspace /path/to/workspace
# user/global scope where supported:  --user
```

Flags: `--workspace PATH` or `--remote user@host:PATH`, `--target DIR`
(default `$PWD`), `--skills-dir DIR`, `--instructions FILE`,
`--hermes-home DIR`, `--user`, `--dry-run`, `--with-principles` (optional starter
`principles/` set copied into the workspace, copy-if-absent), `--force`. Idempotent; backs up the
instruction file before writing its marker-bounded block and backs up an
existing `config.json` before changing it. Changing the configured
workspace requires `--force`.

> Hermes (Nous Research) keeps state under `$HERMES_HOME` (default
> `~/.hermes`), discovers skills as `skills/<category>/<skill>/SKILL.md`
> (hence the `dinomem` category), auto-loads project `AGENTS.md` as a
> context file, and owns curated memory at `~/.hermes/memories/` — this
> adapter never writes there. Project-local skills require
> `hermes skills trust`; the user-global location used here does not.

## Verify / uninstall

```bash
bash adapters/hermes/verify.sh --target /path/to/project
bash adapters/hermes/uninstall.sh --target /path/to/project [--dry-run]
```

Pass the same `--skills-dir`/`--instructions`/`--user` you installed with
if you customized them (verify/uninstall also read the instruction file
back from config). Uninstall removes the wrapper skills, config, and
instruction block; it never touches workspace data or `MEMORY.md` (an installed
`principles/` set is user-owned and kept). Verify
honors `DINOMEM_SSH_OPTS` for non-default SSH identity/known-hosts setups.

## What gets installed

- Wrapper skills in `$HERMES_HOME/skills/dinomem/` (default `~/.hermes/skills/dinomem/`, category layout): `neuron-tools`,
  `retrieval-routing`, `project-notes`, `note-claim`, `dinomem-debug`,
  `synthesize-from-doc` — exact neuron CLIs, retrieval routing, and the
  owner-only corpus/session gate.
- Config at `<skills-dir>/dinomem-neuron-hermes/config.json` (mode,
  workspace, target, skills dir, instruction file, version) — skills read
  it; no hardcoded paths.
- `schedules.md` next to the config: judgment jobs to schedule on the
  workspace host. The installer creates no cron jobs or timers.
- A marker-bounded block in `AGENTS.md` in the project root (Hermes auto-loads it as a context file) (replaced in place).

## Non-goals

No Docker or TEI install. No harness config patching beyond the
instruction block above. No `MEMORY.md` rewrite — Hermes memories (`~/.hermes/memories/MEMORY.md`, `USER.md`) stays
yours. No cron/timer creation. Bulk extraction/review/synthesis stays on
the workspace host; this adapter is the operator surface, not a second
data plane. Compaction-model config is an optional, harness-dependent
capability (see [docs/HARNESS.md](../../docs/HARNESS.md#optional-capabilities));
absent a declared knob, compaction is runtime-managed and bulk model
routing stays on the workspace host.
