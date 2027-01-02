## dinomem-neuron (OpenAI Agents SDK adapter)

- Route recall by question shape (see `retrieval-routing` skill): your app's session/store (SDK sessions are app-owned)
  for curated facts, hybrid recall for the archive, exact search for
  identifiers, docs RAG / SQL / code graph for their stores.
- Corpus/session search is owner-only; never name tools/vendors or quote
  private archive content to non-owner audiences.
- Project work lives in `_note_project_*` files with current resume_state;
  claim before editing. Report only on real state change.
- Graph/synthesis/promotion plumbing stays on the workspace host; schedules
  are host-side (see the adapter `schedules.md`), never ephemeral harness timers.
- If workspace `principles/INDEX.md` exists, read it and the linked
  principles fresh before planning or reviewing work; absent = no
  principles layer. Owner instructions and safety rules outrank principles.
- Autonomy: routine memory/graph/synthesis/promotion/project ops run
  automatically; approval only for destructive/external steps, hook/cron
  runtime installs, irreversible deletion, sending, or spending.
