---
description: Session resume, rebuilds context from the repo and says where we left off. Alone, it plays the debrief handover if one waits, else resumes by deduction. With open, plays the next brief queue entry, a handover or a plan prompt. With prompt, returns the restart prompt.
argument-hint: "[open [entry] | prompt | what to work on, optional]"
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" *)
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --list-briefs *)
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --read-brief *)
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --write-brief *)
---
Argument: $ARGUMENTS

**BRIEF** mode. Load the `fstack:fstack` skill to resolve `$SKILL`, the procedure follows below.
No argument: look at the queue first, `bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --list-briefs --data "${CLAUDE_PLUGIN_DATA}"`.
A `handover` waits: play it with `bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --read-brief --name handover --data "${CLAUDE_PLUGIN_DATA}"`, which marks it played, and follow it after checking it is still fresh.
Only plans wait: list them and ask which one to play, never start a plan on your own. Nothing waits: resume by deduction.
Argument `open`: read the next queue entry, then follow it after checking it is still fresh:
`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --read-brief --data "${CLAUDE_PLUGIN_DATA}"`
Argument `open <entry>` (`plan-x`, `x` or `handover`): same command, plus `--name <entry>`.
Argument `prompt`: the only deliverable is the mode's restart prompt, in a `text` block, also queued with `bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-startup.sh" --write-brief --data "${CLAUDE_PLUGIN_DATA}"`, the prompt on stdin through the heredoc from `SKILL.md`.
Any other argument: it is the session's intent, and it comes before deduction.

If the procedure does not appear below, read `references/MODE-BRIEF.md` in full before the first move.

!`bash "${CLAUDE_PLUGIN_ROOT}/skills/fstack/scripts/ctx-mode.sh" brief`
