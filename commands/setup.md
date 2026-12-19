---
description: Installs the context convention in the current project, without overwriting anything.
argument-hint: "[project profile, optional]"
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" *)
---
Imposed profile: $ARGUMENTS

**SETUP** mode. Load the `fstack:fstack` skill to resolve `$SKILL`, the procedure follows below.

If the procedure does not appear below, read `references/MODE-SETUP.md` in full before the first move.

!`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" setup`
