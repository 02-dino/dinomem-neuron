# Fail loud, not silent

A visible failure is a gift; a silent one compounds. Systems and agents should surface errors early, with enough context to act on.

## In practice

- Never swallow an error to keep output looking clean.
- Distinguish 'checked, nothing there' from 'could not check'.
- Report partial completion as partial, with what remains.

## Watch out

Retries that hide a persistent failure are silence with extra steps.
