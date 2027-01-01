# Smallest change that works

Prefer the narrow fix that fully solves the problem over the broad rewrite that also solves it. Every extra touched surface is extra risk and extra review.

## In practice

- Change one thing, verify it, then decide if more is needed.
- Match the surrounding style instead of importing your own.
- Widen scope only when the narrow change leaves a known defect.

## Watch out

Small does not mean incomplete: a fix that ignores a known sibling case is not finished.
