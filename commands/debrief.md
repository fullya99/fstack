---
description: "Session debrief: syncs the three pillars, archives what is stale, holds the budget, queues the restart prompt."
argument-hint: [free note on the session, optional, no-brief to skip queuing a prompt, full to force every phase with the contradictor]
allowed-tools: Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" *)
---
Session note: $ARGUMENTS

If the note is or starts with `full`, take the complete path: all phases, phase 4 whole with the contradictor.

**DEBRIEF** mode. Load the `fstack:fstack` skill to resolve `$SKILL`, the procedure follows below.
After the commit, write the marker:
`bash "$SKILL/scripts/ctx-startup.sh" --write-marker --data "${CLAUDE_PLUGIN_DATA}"`
Then, unless the note contains `no-brief`, queue the restart prompt with the `--write-brief` command from `SKILL.md` ("Debrief marker and restart prompt"), with `--data "${CLAUDE_PLUGIN_DATA}"`.

If the procedure does not appear below, read `references/MODE-DEBRIEF.md` in full before the first move.

!`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" debrief`
