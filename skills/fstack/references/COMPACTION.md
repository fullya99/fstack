# COMPACTION: what survives a compaction, and what fstack does about it

> A compaction replaces the conversation with a summary. What must come back is written in the
> repo, or injected again by a command or a hook. Facts below were read or measured on 2026-12-19.

## Claude Code

| Fact | Source |
|---|---|
| On a model with a 1M window, automatic compaction starts near 367,000 tokens (setting `auto` at 400K) | https://code.claude.com/docs/en/model-config |
| After a compaction, the rendered content of the last invocation of each skill is attached again. The docs give 5,000 tokens per skill and 25,000 in all, keeping the start | https://code.claude.com/docs/en/skills |
| Measured: the 5,000 token cap did not apply. A 46,388 character body and a 27,785 character injection came back whole (Claude Code 2.1.353, `-p`, haiku) | measured 2026-12-19 |
| A command from `commands/` is attached again like a skill, with its rendered body. Seen in one process only. Across three processes linked by `--resume`, it did not come back | measured 2026-12-19 |
| A rule with a `paths:` list and a nested `CLAUDE.md` are not read again after a compaction, they fall to the summary until a file of their scope is read again. A rule that must hold stays in the root `CLAUDE.md`. Claude Code only | https://code.claude.com/docs/en/context-window |
| An injected output over 30,000 characters is replaced by a pointer to a file (measured at 39,220 characters: a 2,208 character pointer). The default is 30,000, set by `bashOutputMaxChars` | https://code.claude.com/docs/en/tools-reference |
| A file read by a tool is summarized. The root `CLAUDE.md` is read again from disk | https://code.claude.com/docs/en/context-window |
| The output of a `SessionStart` hook with source `compact` is added to the compacted context, 10,000 characters at most | https://code.claude.com/docs/en/hooks |
| The output of a `PreCompact` hook guides the summary, 10,000 characters at most | https://code.claude.com/docs/en/hooks |
| An injected command that fails aborts the whole command. `disableSkillShellExecution` replaces it with a refusal text | https://code.claude.com/docs/en/skills |
| `cat` of a plugin file is refused at injection, a rule without quotes does not cover a command with quotes. `bash "${CLAUDE_PLUGIN_ROOT}/..."` passes when the rule and the command are written identically | measured 2026-12-19 |

## Codex

| Fact | Source |
|---|---|
| Skills live in `.agents/skills` and `$HOME/.agents/skills`. Since 0.176.0 the list given to the model carries names and paths, no description | https://developers.openai.com/codex/skills.md |
| `SessionStart` hooks take the sources `startup`, `resume`, `clear`, `compact` and `fork`, and run again after a compaction | https://learn.chatgpt.com/docs/hooks.md |
| The output of a `PreCompact` hook is ignored | https://learn.chatgpt.com/docs/hooks.md |
| Context added by a hook is capped near 2,500 tokens by default (`additionalContextLimit`) | https://learn.chatgpt.com/docs/hooks.md |
| Codex compacts by itself, default window 272,000 tokens. What survives its compaction is not documented | https://learn.chatgpt.com/docs/models.md |
| `codex debug prompt-input` shows `AGENTS.md` in the context and a skill list without descriptions (Codex 0.179.0, no login) | measured 2026-12-19 |

## Budgets

Characters, at 3.2 characters per token.

| Surface | Budget |
|---|---|
| A command rendered with its mode (header plus `references/MODE-*.md`) | 16,000 |
| Output of `ctx-startup.sh` after a compaction | 6,000 |
| Output of `ctx-precompact.sh` | 1,500 |
| Hard ceiling, an injected output beyond it becomes a pointer | 30,000 |

The mode files stay in `references/`, one copy, read as is on every platform. Under Claude Code
the command injects the file with `scripts/ctx-mode.sh <mode>`, so the procedure comes back
after a compaction in the process that ran the command. Elsewhere, or when it is not in the
context, the mode file is read in full before the next move.

## Writing for a compaction

- A state that matters is written in the repo when it is decided, not at the end of the session.
- The contract and the order of the phases sit in the first 2,000 characters of a mode.
- A hook states findings, never orders.

## Codex hook: documented, not yet played

The hook below follows the file format of https://learn.chatgpt.com/docs/hooks.md (read
2026-12-19). It has not been played: Codex was not logged in on the measuring machine, so the
behavior after a real compaction is unproven. The project folder must be trusted for
`.codex/hooks.json` to load. Adjust the path to where the skill is installed.

```json
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "compact",
        "hooks": [
          {
            "type": "command",
            "command": "bash \"$HOME/.agents/skills/fstack/scripts/ctx-startup.sh\"",
            "timeout": 10
          }
        ]
      }
    ]
  }
}
```

fstack does not write this file. Setting it up is the operator's choice.
