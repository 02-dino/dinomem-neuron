---
name: neuron-tools
description: CLI spec (path, subcommands, flags, defaults, output fields, caveats) for the dinomem-neuron tools session_search, docs_search, data_query, data_register, code_graph and code_query. Read this before constructing a call to any of them when you are unsure of the exact flags or output shape. WHICH tool to pick is the retrieval-routing skill; this skill is HOW to call it.
---

# Neuron tools — call spec (dinomem-neuron)

WHY this is a skill and not TOOLS.md: OpenClaw retired TOOLS.md (skills define
how tools work; AGENTS.md carries the one-line WHEN). The WHEN for these tools
lives in the managed `dinomem-neuron` block of AGENTS.md
(`retrieval_tools_quickref`) and in the `retrieval-routing` skill.

Run every command from the workspace root (`DINOMEM_WORKSPACE_PLACEHOLDER`) with
plain `python3` (neuron deps — langchain/chroma/duckdb/tree-sitter — are
installed into that interpreter). Fields a tool returns come back in its
response; they are listed here only where they shape how to read it.

## session_search

```yaml
session_search:
  path: tools/session_search.py
  type: exec
  db: kb/vector_db_sessions
  capabilities:
    - session_deep_recall
    - semantic_search_archived_sessions
    - recency_weighted_reranking
    - list_indexed_sessions
  scope: |
    Indexes only archived session .jsonl within the last 21 days (MAX_AGE_DAYS),
    ingested by procedures/session_ingest.py (cron via auto_session_reset.py,
    every 15 min). If the DB is missing, the tool errors with a build hint.
  inputs:
    query:
      type: string
      required: false
      note: "Positional. Required unless --list. Use natural language, not code identifiers."
    k:
      type: integer
      required: false
      default: 5
      note: "Number of results after recency-weighted rerank."
    session:
      type: string
      required: false
      note: "Filter by session name substring (--session)."
    list:
      type: boolean
      required: false
      note: "List all indexed sessions; no query needed (--list)."
    json:
      type: boolean
      required: false
      default: false
      note: "Output raw JSON instead of formatted text (--json)."
  output:
    type: list
    structure: chunks_with_metadata
    fields:
      - content: "Chunk text (consecutive user+assistant exchanges)."
      - score: "Relevance score (rounded). Reranked: large score gap => relevance wins; near-tie => recency decides."
      - session_name: "Source session identifier."
      - archived_date: "Date the session was archived (YYYY-MM-DD)."
      - chunk_index: "Position of chunk within the session."
      - source_file: "Archived .jsonl filename."
  constraints:
    mode: read_only
  libraries:
    - langchain_chroma
    - langchain_huggingface
    - sentence-transformers (multilingual-e5-small, local)
```

## docs_search

```yaml
docs_search:
  path: tools/docs_search.py
  type: exec
  db: kb/vector_db_docs
  capabilities:
    - semantic_search_long_docs
    - structure_aware_retrieval
    - filter_by_document
    - filter_by_section
    - list_indexed_documents
  note: errors with a build hint if kb/vector_db_docs is missing (run docs_ingest.py)
  inputs:
    query:
      type: string
      required: false
      note: "Positional. Required unless --list. Natural language."
    k:
      type: integer
      required: false
      default: 5
      note: "Number of results (--k)."
    doc:
      type: string
      required: false
      note: "Filter by document title/filename substring (--doc)."
    section:
      type: string
      required: false
      note: "Filter by section title substring (--section)."
    max_chars:
      type: integer
      required: false
      default: 1500
      note: "Truncate chunk content (--max-chars)."
    list:
      type: boolean
      required: false
      note: "List all indexed documents; no query needed (--list)."
    json:
      type: boolean
      required: false
      default: false
      note: "Output raw JSON instead of formatted text (--json)."
  output:
    type: list
    structure: chunks_with_metadata
    fields:
      - content: "Chunk text (section-aware)."
      - score: "Relevance score."
      - doc_title: "Source document title/filename."
      - section_title: "Section the chunk belongs to."
      - chunk_index: "Position of chunk within the document."
  constraints:
    mode: read_only
  libraries:
    - langchain_chroma
    - langchain_huggingface
    - sentence-transformers (multilingual-e5-small, local)
```

## data_query

```yaml
data_query:
  path: tools/data_query.py
  type: exec
  db: kb/data_store/data.duckdb
  catalog: kb/data_store/catalog.json
  capabilities:
    - exact_sql_retrieval
    - csv_json_parquet_ingest
    - semi_structured_nested_json
    - filter_range_sort_aggregate
    - multi_table_one_db
    - list_catalog_tables
    - select_only_readonly
  inputs:
    sql:
      type: string
      required: false
      note: "SELECT-only query (--sql). Non-SELECT rejected."
    table:
      type: string
      required: false
      note: "Scope/inspect one catalog table (--table)."
    list:
      type: boolean
      required: false
      note: "List catalog tables+schema+keywords; no sql needed (--list)."
    format:
      type: string
      required: false
      default: text
      note: "text|json output (--format)."
  output:
    type: list
    structure: rows
  constraints:
    mode: read_only
  libraries:
    - duckdb
```

## data_register

```yaml
data_register:
  path: procedures/data_register.py
  type: exec
  db: kb/data_store/data.duckdb
  catalog: kb/data_store/catalog.json
  capabilities:
    - materialize_csv_json_parquet
    - infer_column_types
    - write_catalog_entry
    - refresh_prune_hash_skip
    - nested_json
  inputs:
    file:
      type: string
      required: false
      note: "Source file to register (--file); csv|json|parquet."
    name:
      type: string
      required: false
      note: "Table name (--name); SQL-safe identifier."
    desc:
      type: string
      required: false
      note: "One-line dataset description (--desc)."
    keywords:
      type: string
      required: false
      note: "Comma-separated routing keywords (--keywords)."
    list:
      type: boolean
      required: false
      note: "List registered tables (--list)."
    dry_run:
      type: boolean
      required: false
      note: "Validate readability; no write (--dry-run)."
    refresh:
      type: boolean
      required: false
      note: "Re-scan sources; update schema/rows; prune vanished (--refresh)."
  output:
    type: text
  constraints:
    mode: read_write
  libraries:
    - duckdb
```

## code_graph

```yaml
code_graph:
  path: procedures/code_graph.py
  type: exec
  db: kb/code_graph/
  purpose: "ZERO-LLM code-structure indexer. tree-sitter AST -> nodes(file|function|class|method w/ file:line) + edges(calls|imports|inherits|contains, provenance extracted|inferred) into a SEPARATE code graph (reuses the graph_store SQLite backend, not the memory DB file). Build the structural index ONCE at $0, then code_query serves scoped subgraphs instead of grep+read whole files into context (~20x fewer tokens on big repos)."
  capabilities:
    - ast_extract_no_llm
    - path_and_line_nodes
    - extracted_inferred_provenance
    - git_incremental_rebuild
    - churn_node_weight
  inputs:
    path:
      type: string
      required: false
      note: "Root to index (--path). Ladder: --path > DINOMEM_CODE_ROOTS env > agent workspace > ~/.openclaw."
    lang:
      type: string
      required: false
      note: "Restrict to one lang key, e.g. python (--lang). Default: all allowlisted extensions."
    full:
      type: boolean
      required: false
      note: "Force full rebuild (--full). Default: git-incremental when a prior DB+sha+cache exist (re-parses ONLY changed files; fail-open to full)."
  output:
    note: "Summary: mode (full|incremental|noop), node/edge counts, built_at_sha, parse_errors."
  constraints:
    mode: read_write
  libraries:
    - tree-sitter-language-pack (or tree-sitter + tree-sitter-languages)
  caveat: "OPTIONAL dep. Missing tree-sitter -> code_graph OFFLINE (fail-soft, rest of neuron unaffected). ZERO LLM in the build path by design."
```

## code_query

```yaml
code_query:
  path: tools/code_query.py
  type: exec
  db: kb/code_graph/code_graph.json
  purpose: "Query the code-structure graph. Ask for a SCOPED subgraph (what a symbol calls / is called by / inherits / lives in, or the edge path A->B) with file:line + EXTRACTED/INFERRED tags, instead of grep+read whole files. Reuses graph_search traversal (no fork)."
  subcommands:
    - "explain <symbol>   # neighborhood: contains/calls/called-by/imports/inherits, each file:line + provenance"
    - "path <A> <B>       # shortest edge path A -> B (how one symbol reaches another)"
    - "query \"<nl>\"       # fuzzy-find best-matching symbol then explain it"
  inputs:
    hops:
      type: integer
      required: false
      note: "Traversal depth for explain/query (--hops, default 1)."
    path_prefix:
      type: string
      required: false
      note: "Scope to a file-path prefix, e.g. procedures/ (--path)."
    db:
      type: string
      required: false
      note: "Code graph json path (--db, default kb/code_graph/code_graph.json)."
  output:
    note: "Grouped edges w/ file:line + EXTRACTED/INFERRED tags. Prints a [stale] warning when built_at_sha != repo HEAD (refresh via code_graph.py). Also served fused via the hybrid_recall CODE leg for 'what does X do AND why'."
  constraints:
    mode: read_only
```
