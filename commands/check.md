---
description: Checks CLAUDE.md and AGENTS.md against the code and trims what can be trimmed.
argument-hint: "[file or folder, empty = the repo]"
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" *)
---
To check first: $ARGUMENTS

**CHECK** mode. Load the `fstack:fstack` skill to resolve `$SKILL`, the procedure follows below.

If the procedure does not appear below, read `references/MODE-CHECK.md` in full before the first move.

!`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" check`
