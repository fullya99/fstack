<!--
Block to paste at the end of the project's CLAUDE.md (or AGENTS.md).
Create the file if it does not exist. Adapt the paths if the project uses others.
Keep it short: CLAUDE.md is loaded every session, it is the most expensive surface.
-->

## Context convention

The repository is the source of truth, not the conversation. A cold restart costs no information.

**At the start of a session**, read in this order: the "Resume state" block of `TODOS.md` and
nothing else in the file, the useful section of `CODEMAP.md` or of the zone's map, the last 2 or
3 entries of `CHANGELOG.md`, then only the `docs/` pages of the task. `docs/README.md` is the
index, `docs/decisions/` holds the choices already made.

**Never read `archives/` on resume**, it is false or cold by construction. To search it, go
through the `fstack` skill, which returns the provenance with the excerpt.

**At the end of a session**, run `/fstack:debrief` if the plugin is loaded (`$fstack debrief` in Codex), or ask to tidy the project.

- A lasting preference goes in this file, not in the tool's automatic memory, so that memory does not fill up first.
- No silent deletion: what is obsolete goes in `archives/` with its reason.
- No known-false claim left in the docs or in the pillars.
- One piece of knowledge has one owner: a decision in an ADR, a pitfall in the module page or
  the map of its zone, a durable preference here.
- No work in progress without a task written in `TODOS.md`.
- This file aims at 100 lines and carries neither state nor story.
- Never a secret in a tracked file. Say where the key is, not what it is worth.

## Done means

You are done when `<the project's verification command>` passes. Include its output when you
report back. If a check looks wrong, or you cannot reach something you need, stop and say what is
blocking you instead of working around it.

<!-- fstack:orchestration -->
## Orchestration

- The main session orchestrates and keeps the judgment: framing, arbitration, irreversible decision, validation.
- Each task goes to the cheapest sub-agent profile that meets its done criterion. The fstack profiles exist only if the plugin is loaded, without it the lines read as a split into steps you verify yourself.
- The detail is in the `DELEGATION.md` reference of the `fstack` skill, if the plugin is loaded.
