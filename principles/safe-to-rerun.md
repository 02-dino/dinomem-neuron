# Safe to re-run

Operations should tolerate being run twice: installers, migrations, jobs, and scripts. Idempotency is what makes recovery boring instead of scary.

## In practice

- Check current state before writing; converge instead of duplicating.
- Make retries resume from checkpoints, not restart from zero.
- Test the second run, not only the first.

## Watch out

If re-running is dangerous, that danger belongs in the docs and the guardrails, not in memory.
