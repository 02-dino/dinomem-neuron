# dinomem-neuron with ChatGPT — remote API / MCP only

ChatGPT connects through a remote bridge; there is no local adapter. It has
no local workspace, no shell, and no skills directory on your machine, so
there is nothing to install locally and `--harness chatgpt` fails closed
pointing here. The neuron workspace stays on your host; ChatGPT
reaches it only through a remote bridge **you** host and authenticate.

## The two supported bridges

| Bridge | How | Notes |
|---|---|---|
| **MCP connector** | Run an MCP server on the workspace host (or a host that can SSH to it) exposing the neuron tools below; add it as a connector in ChatGPT | Preferred: tool-shaped, per-tool descriptions carry the routing discipline |
| **Custom GPT Action / API** | Expose the same tools as an HTTPS OpenAPI action from your host | Same tool set; you own auth, TLS, and rate limits |

Either way the bridge is a thin wrapper over the exact workspace CLIs —
the same ones every adapter skill uses:

- `python3 tools/hybrid_recall.py [--k K] [--json] "<query>"` — archive recall (**owner-only**)
- `python3 tools/session_search.py [--k K] [--json] "<query>"` — archived sessions (**owner-only**)
- `python3 tools/docs_search.py [--k K] [--json] "<query>"` — docs RAG
- `python3 tools/code_query.py explain|path|query|projects|anchors ...` — code graph
- `python3 tools/data_query.py --sql "<SELECT ...>"` — read-only structured data

## Non-negotiables for the bridge

- **Owner authentication on the bridge itself** (bearer token / OAuth you
  control). Corpus and session search expose the owner's full archive;
  never expose them unauthenticated, and never to non-owner audiences —
  non-owners get summaries with generic source categories, never raw
  archive content or tool/vendor names.
- **Read-only tool surface.** No note writes, no claim/edit tools, no shell
  passthrough through ChatGPT. Writes happen in a harness with a workspace
  (OpenClaw, Muse, Claude Code, Codex, Cursor, Hermes, generic) or via the
  OpenAI Agents SDK adapter in your own app.
- **Secrets stay on the workspace host.** The bridge runs there (or SSHes
  there); ChatGPT never receives workspace credentials or paths beyond what
  tool output itself contains.
- **Principles stay host-side.** The optional workspace `principles/` set
  (installed with `--with-principles` on a local harness) is read fresh by
  the host-side advancer/improver jobs; expose it read-only through the
  bridge only if you want ChatGPT grounded in it too.
- **Schedules stay host-side.** Graph/synthesis/promotion and the judgment
  jobs run from the workspace host's crontab/systemd (see any adapter's
  `schedules.md`); ChatGPT triggers none of them.
- ChatGPT's own memory/custom instructions are the curated layer on that
  surface; neuron recall complements it and never rewrites it — the same
  MEMORY.md rule as every other harness.

## Verification status

Documented, not installer-tested: there is no local install to test. The
tool CLIs above are the same ones exercised by every adapter's skills; the
bridge implementation (MCP server or OpenAPI action) is yours to host.
