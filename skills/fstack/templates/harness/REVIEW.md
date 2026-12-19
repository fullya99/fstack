# Review instructions

<!-- Whoever owns the code writes this file. Keep it short. Fill the brackets, delete this comment. -->

Failure in this repo means [the worst thing a bug can cause here, for example "someone sees
another user's data"]. That is always Important.

- A claim about behavior needs a file and a line as evidence.
- If a bug is part of a pattern, say so, so every case gets fixed.
- When [this part] changes, check [what broke there last time].
- A false sentence in `CLAUDE.md`, `CODEMAP.md` or `docs/` is a finding, with the file and line that disprove it.
- Skip lockfiles, generated code, and anything CI already checks.
- Style and naming are a Nit. Report five of those at most.
