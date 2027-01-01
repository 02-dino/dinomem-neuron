"""dinomem-neuron tools for the OpenAI Agents SDK (Python).

Wraps the exact neuron workspace CLIs as SDK function tools, plus a memory
hooks class. The workspace (local path or SSH remote) comes from the adapter
config the installer wrote (``skills/dinomem-neuron-openai-agents-sdk/
config.json`` next to this module), or ``DINOMEM_NEURON_CONFIG`` /
``DINOMEM_NEURON_WORKSPACE`` / ``DINOMEM_NEURON_REMOTE`` env overrides.

Owner gate: corpus/session tools (hybrid recall archive legs, session
search) expose the owner's full archive. They refuse to run unless the
*application* (not the model) sets ``DINOMEM_NEURON_OWNER_LANE=1`` — the
model cannot set env vars, so a non-owner-facing agent cannot talk its way
past the gate. Docs/code/data tools are not owner-gated.

This module imports cleanly without the SDK installed (tools degrade to
plain functions), so it can be unit-tested anywhere; with ``openai-agents``
installed the same functions become real ``@function_tool`` tools.
"""
from __future__ import annotations

import json
import os
import shlex
import subprocess
import time

try:  # OpenAI Agents SDK (pip install openai-agents)
    from agents import RunHooks, function_tool

    SDK_AVAILABLE = True
except Exception:  # pragma: no cover - exercised when SDK absent
    SDK_AVAILABLE = False

    def function_tool(fn=None, **_kwargs):
        return fn if fn is not None else (lambda f: f)

    class RunHooks:  # minimal stand-in so subclassing works without the SDK
        pass


_HERE = os.path.dirname(os.path.abspath(__file__))
_MAX_CHARS = 20000
_TIMEOUT_S = 120


def load_config() -> dict:
    """Adapter config: env overrides win, then installer-written config.json."""
    cfg = {}
    path = os.environ.get("DINOMEM_NEURON_CONFIG") or os.path.join(
        _HERE, "skills", "dinomem-neuron-openai-agents-sdk", "config.json")
    if os.path.exists(path):
        with open(path) as f:
            cfg = json.load(f)
    if os.environ.get("DINOMEM_NEURON_WORKSPACE"):
        cfg.update(mode="local", workspace=os.environ["DINOMEM_NEURON_WORKSPACE"])
    if os.environ.get("DINOMEM_NEURON_REMOTE"):
        cfg.update(mode="remote", workspace=os.environ["DINOMEM_NEURON_REMOTE"])
    return cfg


def _owner_lane() -> bool:
    return os.environ.get("DINOMEM_NEURON_OWNER_LANE") == "1"


def run_neuron(argv: list[str], *, owner_only: bool = False) -> str:
    """Run a neuron workspace CLI (argv relative to the workspace root)."""
    if owner_only and not _owner_lane():
        return ("REFUSED: corpus/session search is owner-only. The application "
                "must set DINOMEM_NEURON_OWNER_LANE=1 for owner lanes; "
                "non-owner audiences get summaries, never raw archive content.")
    cfg = load_config()
    mode, workspace = cfg.get("mode"), cfg.get("workspace")
    if not workspace:
        return ("ERROR: no dinomem-neuron workspace configured. Run the "
                "openai-agents-sdk adapter installer or set "
                "DINOMEM_NEURON_WORKSPACE / DINOMEM_NEURON_REMOTE.")
    python = os.environ.get("DINOMEM_NEURON_PYTHON", "python3")
    if mode == "remote":
        host, _, rpath = workspace.partition(":")
        cmd = "cd " + shlex.quote(rpath) + " && " + " ".join(
            shlex.quote(a) for a in [python] + argv)
        full = ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", host, cmd]
    else:
        full = [python] + argv
    try:
        proc = subprocess.run(full, cwd=None if mode == "remote" else workspace,
                              capture_output=True, text=True, timeout=_TIMEOUT_S)
    except (OSError, subprocess.TimeoutExpired) as e:
        return f"ERROR: neuron tool failed to run: {e}"
    out = (proc.stdout or "") + (("\n[stderr]\n" + proc.stderr) if proc.stderr else "")
    if proc.returncode != 0:
        out = f"[exit {proc.returncode}]\n" + out
    return out[:_MAX_CHARS] or "(no output)"


# Plain implementations (unit-testable without the SDK) ----------------------
def hybrid_recall_impl(query: str, k: int = 8) -> str:
    return run_neuron(["tools/hybrid_recall.py", "--k", str(k), query], owner_only=True)


def session_search_impl(query: str, k: int = 8) -> str:
    return run_neuron(["tools/session_search.py", "--k", str(k), query], owner_only=True)


def docs_search_impl(query: str, k: int = 8) -> str:
    return run_neuron(["tools/docs_search.py", "--k", str(k), query])


def code_query_impl(args: str) -> str:
    return run_neuron(["tools/code_query.py"] + shlex.split(args))


def data_query_impl(sql: str) -> str:
    if not sql.strip().lower().startswith(("select", "with")):
        return "REFUSED: data_query is read-only; only SELECT/WITH queries run."
    return run_neuron(["tools/data_query.py", "--sql", sql])


# SDK function tools ----------------------------------------------------------
@function_tool
def hybrid_recall(query: str, k: int = 8) -> str:
    """Hybrid recall over the owner's memory archive (owner lane only)."""
    return hybrid_recall_impl(query, k)


@function_tool
def session_search(query: str, k: int = 8) -> str:
    """Search archived sessions for the exact exchange (owner lane only)."""
    return session_search_impl(query, k)


@function_tool
def docs_search(query: str, k: int = 8) -> str:
    """Semantic search over ingested long documents (docs RAG)."""
    return docs_search_impl(query, k)


@function_tool
def code_query(args: str) -> str:
    """Code-structure graph, e.g. 'explain <symbol>', 'path <a> <b>', 'projects'."""
    return code_query_impl(args)


@function_tool
def data_query(sql: str) -> str:
    """Read-only exact SQL (SELECT only) over registered datasets."""
    return data_query_impl(sql)


NEURON_TOOLS = [hybrid_recall, session_search, docs_search, code_query, data_query]


def memory_instructions() -> str:
    """Instruction fragment the installer wrote, for Agent(instructions=...)."""
    path = os.path.join(_HERE, "instructions.md")
    if os.path.exists(path):
        return open(path).read()
    return ("Route recall by question shape: curated facts from app memory, "
            "hybrid recall for the archive, exact search for identifiers, "
            "docs RAG / SQL / code graph for their stores. Corpus/session "
            "search is owner-only. If workspace principles/INDEX.md exists, "
            "read it and the linked principles fresh before planning or "
            "reviewing work.")


class DinomemMemoryHooks(RunHooks):
    """Memory lifecycle hooks: audit trail + owner-lane visibility.

    Pass to ``Runner.run(agent, ..., hooks=DinomemMemoryHooks())``. Appends
    JSONL events to ``DINOMEM_NEURON_HOOK_LOG`` when set; otherwise no-op.
    Hooks observe only — the owner gate lives in the tools themselves.
    """

    def _log(self, event: str, **fields) -> None:
        path = os.environ.get("DINOMEM_NEURON_HOOK_LOG")
        if not path:
            return
        record = {"ts": time.time(), "event": event,
                  "owner_lane": _owner_lane(), **fields}
        with open(path, "a") as f:
            f.write(json.dumps(record) + "\n")

    async def on_agent_start(self, context, agent) -> None:
        self._log("agent_start", agent=getattr(agent, "name", str(agent)))

    async def on_agent_end(self, context, agent, output) -> None:
        self._log("agent_end", agent=getattr(agent, "name", str(agent)))

    async def on_tool_start(self, context, agent, tool) -> None:
        self._log("tool_start", tool=getattr(tool, "name", str(tool)))

    async def on_tool_end(self, context, agent, tool, result) -> None:
        self._log("tool_end", tool=getattr(tool, "name", str(tool)))
