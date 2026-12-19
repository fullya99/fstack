---
description: Turns an idea into a sourced implementation plan, then into an execution prompt.
argument-hint: "[the idea to plan]"
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" *)
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --write-brief *)
---
Idea to plan: $ARGUMENTS

**PLAN** mode. Load the `fstack:fstack` skill to resolve `$SKILL`, the procedure follows below.
Phase 5: the execution prompt goes into the brief queue, one entry per plan, and the chat gets a single line:
`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --write-brief --plan plans/<slug>.md --data "${CLAUDE_PLUGIN_DATA}"`, with the prompt on stdin through the heredoc from `SKILL.md`.

If the procedure does not appear below, read `references/MODE-PLAN.md` in full before the first move.

!`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" plan`
