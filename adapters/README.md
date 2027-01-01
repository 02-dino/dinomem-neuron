# Adapters — choose your harness

dinomem-neuron core is harness-agnostic (see [docs/HARNESS.md](../docs/HARNESS.md),
which extends the dinomem base harness spec). Supported harnesses: OpenClaw,
Muse, Claude Code, Codex, Cursor, Hermes, the OpenAI Agents SDK, and generic
for any other shell-capable agent; ChatGPT connects through a remote API/MCP
bridge. An adapter wires a specific agent harness to an existing
dinomem-neuron workspace using that harness's own instruction surface and
skills location. Install the dinomem **base** adapter for your harness
first — neuron extends base.

| Harness | Adapter | Install | Verification |
|---|---|---|---|
| OpenClaw | built into `scripts/install.sh` (no flag) | `bash scripts/install.sh --workspace ~/.openclaw/workspace-myagent --agent-id myagent` | live-tested |
| Muse | [`muse/`](muse/README.md) | `bash scripts/install.sh --harness muse --remote user@host:/path/to/workspace` | live-tested |
| Claude Code | [`claude-code/`](claude-code/README.md) | `bash scripts/install.sh --harness claude-code --remote user@host:/path/to/workspace --target .` | installer-tested |
| Codex (OpenAI) | [`codex/`](codex/README.md) | `bash scripts/install.sh --harness codex --remote user@host:/path/to/workspace --target .` | installer-tested |
| Cursor | [`cursor/`](cursor/README.md) | `bash scripts/install.sh --harness cursor --remote user@host:/path/to/workspace --target .` | installer-tested |
| Hermes | [`hermes/`](hermes/README.md) | `bash scripts/install.sh --harness hermes --remote user@host:/path/to/workspace --target .` | installer-tested |
| OpenAI Agents SDK | [`openai-agents-sdk/`](openai-agents-sdk/README.md) | `bash scripts/install.sh --harness openai-agents-sdk --remote user@host:/path/to/workspace --target .` | installer-tested |
| ChatGPT | [`chatgpt/`](chatgpt/README.md) (remote API/MCP only, no local install) | host an authenticated bridge — see the README | documented |
| Any other shell-capable agent | [`generic/`](generic/README.md) | `bash scripts/install.sh --harness generic --remote user@host:/path/to/workspace --target .` | installer-tested |

*Installer-tested* means temp-dir install/verify/idempotent/uninstall/dispatch
in the test suite; OpenClaw and Muse are additionally live-tested. The
native adapters share `adapters/_common.sh` (idempotent install, marker-bounded
instruction block with backup, config backup on change, MEMORY.md never
written, no cron creation); muse/generic use standalone scripts with
identical flag conventions.

Every local harness accepts `--with-principles`: the optional starter
`principles/` set is copied into the workspace copy-if-absent (existing
files never overwritten; uninstall keeps it). Advancer/improver read it
fresh each run when present.

`--harness auto` detects among OpenClaw / Muse / Claude Code / Codex /
Cursor / Hermes and fails closed unless exactly one is present; generic and
openai-agents-sdk are always explicit; `--harness chatgpt` fails closed with
a pointer to the remote-bridge doc. No `--harness` flag selects OpenClaw.
Uninstall mirrors install:
`bash scripts/uninstall.sh --harness <harness> --target <dir>`.

## Writing an adapter — checklist

- [ ] Start from `generic/` (or a native adapter + `_common.sh`); keep the
      layout (`install.sh`, `verify.sh`, `uninstall.sh`, `README.md`,
      `agents-block.md`, `schedules.md`, `skills/`).
- [ ] Declare the capability contract: workspace local|SSH-remote,
      instruction file, skills dir, session source, host scheduler
      (crontab/systemd on the workspace host, never ephemeral timers),
      native memory search, lifecycle hooks, config rules,
      owner/non-owner lanes. Add a capability-matrix row in
      [docs/HARNESS.md](../docs/HARNESS.md) with an honest verification status.
- [ ] Flags: `--workspace|--remote`, `--target`, `--skills-dir`,
      `--instructions`, `--dry-run`, `--force`, `--with-principles`; idempotent;
      marker-bounded instruction block with backup first; config backed up
      before change.
- [ ] Never rewrite `MEMORY.md` unless your harness owns it as generated
      output.
- [ ] Warn if the dinomem base adapter/config for the harness is missing.
- [ ] Corpus/session search owner-only in every skill; generic source
      categories for non-owner audiences.
- [ ] Schedules documented, not created; single-operator cutover
      (shadow-run, then disable the old lane).
- [ ] Temp-dir test: dry-run, install, verify, idempotent, MEMORY.md
      untouched, uninstall, dispatch, auto-detection.
