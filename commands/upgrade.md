---
description: Brings an old context convention up to date.
argument-hint: "[project root, empty = .]"
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" *)
---
Target root: $ARGUMENTS

**UPGRADE** mode. Load the `fstack:fstack` skill to resolve `$SKILL`, the procedure follows below.

If the procedure does not appear below, read `references/MODE-UPGRADE.md` in full before the first move.

!`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" upgrade`
