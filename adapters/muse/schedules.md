# dinomem-neuron schedules (host-side; installer creates none)

**Where schedules live:** create them on the dinomem workspace host (the
machine/VPS where the workspace lives), never as crontab/systemd timers on
the Muse VM — Muse VM timers do not survive to the next day, so a schedule
registered there silently dies. The Muse installer registers no local
crontab/timer. Judgment jobs keep host-side triggers; Muse supervises
over SSH.

Judgment jobs only — graph build, synthesis, promotion, ingest, and code
graph refresh stay on the workspace host under its existing scheduler.

| Job | Suggested cadence | What it does |
|---|---|---|
| Project advancer | Gate-driven / hourly check | Advance one `in_progress` project note a step; only when the pre-gate finds real work; announce state changes only |
| Project improver | Daily | Review one completed-but-unverified project; improve or confirm; stamp verified |
| Daily note review | Daily | Retire notes whose `done_when` is met or past `stale_after`; claim-aware |

Advancer and improver read workspace `principles/INDEX.md` and every
principle it links fresh at the start of each run when present (never from
a cached summary); absent = no principles layer.

Create these on the workspace host (crontab/systemd timer there),
pointing at the workspace in `config.json`. Shadow-run against the old harness first and disable the
equivalent old job at cutover so output never duplicates.

Autonomy: graph, synthesis, contradiction, promotion, advancer, improver,
deleter, and daily review run automatically; approval only for destructive/
external project steps and hook/cron runtime installs. Base routine proposals
auto-apply by default (`DINOMEM_AUTO_APPLY=1`). Report state changes after.
