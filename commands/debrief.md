---
description: "Session debrief: syncs the three pillars, archives what is stale, holds the budget, queues the restart prompt."
argument-hint: "[free note on the session, optional | no-brief | full | full all]"
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" *)
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --write-marker *)
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --write-brief *)
---
Session note: $ARGUMENTS

If the note is or starts with `full`, take the complete path, the contradictor on the pages `ctx-audit.sh --review-list` names. `full all` rereads every page.

**DEBRIEF** mode. Load the `fstack:fstack` skill to resolve `$SKILL`, the procedure follows below.
After the commit, write the marker:
`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --write-marker --data "${CLAUDE_PLUGIN_DATA}"`
Unless the note contains `no-brief`, queue the restart prompt:
`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --write-brief --data "${CLAUDE_PLUGIN_DATA}"`, the prompt on stdin through the heredoc from `SKILL.md` ("Debrief marker and restart prompt").

If the procedure does not appear below, read `references/MODE-DEBRIEF.md` in full before the first move.

!`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" debrief`
