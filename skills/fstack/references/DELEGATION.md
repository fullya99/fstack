# Delegating to agent profiles

The main session orchestrates. It keeps the framing, the arbitration, the irreversible decision
and the validation. What is worth delegating goes to a profile. Valid for any project and any
language.

**Delegate for three reasons**: parallel work on independent batches, a noisy task whose output
would clutter the session, a fresh reviewer.

**Stay in the session** for:
- back-and-forth with the operator, where each answer steers the next move
- phases that share one context, where a fresh agent would read it all again
- a quick edit, a rename, a one-line fix: a new agent costs more than the change

## The profiles

| Profile | Model | Effort | Tools | For |
|---|---|---|---|---|
| `explorer` | `haiku` | low | read and Bash | find, read, inventory, count, summarize a bounded file |
| `tester` | `haiku` | low | read and Bash | run tests, linters and check scripts, return the raw output |
| `runner` | `sonnet` | low | all but `Agent` | mechanical action already decided: rename, supplied patch, regeneration |
| `builder` | `sonnet` | medium | all but `Agent` | implement a framed change, with its tests and docs |
| `researcher` | `sonnet` | medium | web, read and the session's MCP research tools | external information, sourced and dated |
| `expert` | `sonnet` | high | all but `Agent` | unknown root cause, migration, security, delicate code |
| `reviewer` | `sonnet` | high | no write, Bash only to run checks | adversarial review of a diff against its criteria, always fresh |

They are called `fstack:<profile>`. The model is an alias, it pins no version.

## Choosing

The lowest profile that meets the end criterion. A failure goes up one notch once, then the
orchestrator takes over again. A heavier model as a sub-agent is requested explicitly, it is never
the default.

Cross-check an `explorer` or `tester` output before acting: require paths and numbers, rerun a
`grep` or a `wc` on whatever commits the next step. A cheap profile that chains turns on a
multi-step task ends up costing more than one notch above: `haiku` for a closed contract (find,
count, run), not for an investigation.

## The brief

Four elements, in this order:

1. The spec: what we want, in a few lines.
2. The exact paths: files to read, files to write.
3. The end criterion: a command that passes, or an observable fact.
4. The "aim short" instruction.

A fact the orchestrator measured goes into the brief with its command and date. Without them it
is written as "reported" and the profile rechecks it before building on it.

**The reviewer's package.** A bare `git diff` shows neither new files nor the index state. The
orchestrator prepares the package outside the repo and passes it by path:

```bash
P=<scratchpad>/review; mkdir -p "$P"
git status --porcelain > "$P/state.txt"
git diff HEAD > "$P/diff.patch"
# diff --no-index returns 1 on any difference, so xargs returns 123 on a correct package:
# this code judges nothing, count the package files against state.txt.
git ls-files --others --exclude-standard -z | xargs -0 -r -I{} git diff --no-index /dev/null {} >> "$P/diff.patch"
git status --porcelain | cksum > "$P/fingerprint.txt"   # the tree must not move during the review
split -b 60000 "$P/diff.patch" "$P/slice-"               # a read caps around 25,000 tokens
```

The brief names the project's invariants to check first (secrets, remote writes, exit codes,
what `CLAUDE.md` forbids), before the general correctness pass, and tells the reviewer to read the
repo's `REVIEW.md` if it exists (template: `templates/harness/REVIEW.md`). At the end, the
fingerprint is recomputed: if it changed, the review covered another tree. A fresh reviewer then
rereads only what changed since the fingerprint, in a single round. The third round is not
launched: the orchestrator takes over and says what stays open.

**The reviewer's brief without a diff** (new or never reviewed pages). The package is the sources
of truth, not a patch. Sections of the brief:

- Pages: the paths to review, each claim to be checked against reality.
- Sources to set against them: scripts, run logs, the tree, the code, with paths.
- Forbidden: what the reviewer must not open (the conversation notes, the archives, other pages).
- Already known: gaps already found and fixed, so they are not reported again.
- Known false positives: an archive is six lines longer than the original, the provenance header
  that `ctx-archive.sh` adds. Line numbers cited in a dated note describe the file that day. A
  sentence marked as a dated state is not a standing claim.
- Return format: per false or stale sentence, the quote, the proof (path and line or command), a
  verdict. A rule written as a fact is a claim: "every script does X" is checked script by script.

The report comes back in three lines, then the requested detail:

```
Done: <what is finished>
Left: <what is not done>
Surprises: <what the brief did not anticipate>
```

## The limits

- Never two agents on the same files.
- At most five agents in parallel.
- An agent does not launch an agent. The frontmatter holds it: `Agent` is in `disallowedTools` of
  the five profiles that could inherit it, and `explorer` and `tester` list tools without it. A
  plugin cannot set `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`, so the variable is only an extra
  guarantee for the user who sets it.
- A profile does not commit and does not push.
- Each profile carries a `maxTurns` cap: 60 for `explorer` and `tester`, whose contract is closed,
  200 for the others. Beyond it, Claude Code stops the profile and returns its output as partial,
  resumable. The profile hands back a checkpoint on its own a little before the cap.
- A profile that writes goes through the edit tools, never a heredoc or `sed -i` in Bash.

## Setting the main session

Keep the default first and read `/usage` if the session costs too much. On Opus 5.5 the default is
`medium`, which the docs rate equal to Opus 5 at `high` (model-config, read 2026-12-19). Raise to
`high` when `medium` failed on your work. It is set in one of these two ways:

```bash
/effort high                       # saved per model
```

```json
{ "effortLevel": "high" }
```

The second goes in the project's `.claude/settings.json`. Never `CLAUDE_CODE_EFFORT_LEVEL`: that
variable also overrides each profile's `effort` and flattens the whole gradation.

## Aliases by platform

On the Anthropic API, `haiku` and `sonnet` follow the latest version of their family. Elsewhere the
alias depends on the platform. The docs table (model-config, read 2026-12-19) gives `sonnet` as
Sonnet 5.5 on Google Cloud Agent Platform and Foundry, and as Sonnet 4.5 on Bedrock. It gives
`haiku` as Haiku 4.5 everywhere except the Anthropic API. To get another version, pin it with an
environment variable: `ANTHROPIC_DEFAULT_SONNET_MODEL`, `ANTHROPIC_DEFAULT_HAIKU_MODEL` and their
neighbors.

## Without sub-agents

Codex, Hermes and OpenClaw do not all have sub-agents. The doctrine then becomes a split into
steps, each with its end criterion checked before moving to the next, and the review happens in a
fresh session.
