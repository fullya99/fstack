# HARD-RULES: who applies a rule that must hold

> Question for every hard rule: if Claude gets it wrong once, can you undo it? If not, a sentence
> in `CLAUDE.md` is not enough. "A never or always in your CLAUDE.md is still up to the model"
> ([blog post, section 1](https://claude.dev/blog/rethinking-claude-code-best-practices/)).

Loaded by the check mode (phase 3, label `ENFORCE`), by setup and by the audit's section 12.
fstack proposes, the operator pastes. **fstack writes no settings file**: it prints the fragment.
A deny rule can block fstack's own later writes, so the choice stays with the operator
([blog post](https://claude.dev/blog/rethinking-claude-code-best-practices/)).

## The four exits

| Exit | Who applies it | Use it for | Example |
|---|---|---|---|
| deny | the permission system, in every mode including bypass ([permission-modes](https://code.claude.com/docs/en/permission-modes.md)) | a file or an action the model never needs | `Read(/.env)` |
| hook | the harness, on an event | something that must happen every time | a `Stop` hook that runs the checks |
| CI | the forge, after the push | what must hold before merge, whoever wrote it | a job running `scripts/fstack-gate.sh --ci` |
| judgment | the model | a rule with exceptions | "Prefer named exports" |

A hook is for a rule with zero exceptions. "Prefer named exports" has plenty, so it stays in
`CLAUDE.md` ([best-practices](https://code.claude.com/docs/en/best-practices.md)). A hook that only
states a preference gets removed. Stacked capitals on a line (`NEVER`, `IMPORTANT`) are the sign
that the rule wants a hook or a deny.

Even a rule with an exit keeps one plain sentence and its reason in the root `CLAUDE.md`. The auto
mode classifier and project threads read that file, not the deny rules
([auto-mode-config](https://code.claude.com/docs/en/auto-mode-config.md)).

## Deny paths

The syntax is gitignore's ([permissions](https://code.claude.com/docs/en/permissions.md)).

| Rule | Targets |
|---|---|
| `Read(/.env)` | the `.env` at the project root |
| `Read(.env)` | a `.env` in any folder |
| `Read(./.env)` | the `.env` of the current folder |

Limits, each one checked against [permissions](https://code.claude.com/docs/en/permissions.md):

- `Write(...)`, `Grep(...)` and `Glob(...)` never match. Write `Edit` or `Read`. A `Read` deny also
  blocks Edit and Write.
- `grep -r`, a script or `source .env` pass. A deny stops the tools, not the shell.
- `Bash(git push *)` does not see `git -C . push`.
- `.claudeignore` has no effect. Use `Read` denies.
- Deny and ask rules of the project settings apply at once. Allow rules wait for folder trust.
- In an agent's `tools` or `disallowedTools`, an entry with a specifier such as `Bash(git push *)`
  removes the whole tool ([sub-agents](https://code.claude.com/docs/en/sub-agents.md)).

## What each reader sees

| Reader | Sees | Does not see |
|---|---|---|
| Auto mode classifier | the `CLAUDE.md` content loaded at launch: root `CLAUDE.md`, `.claude/CLAUDE.md`, their imports, rules without `paths:` | a nested `CLAUDE.md`, a rule with `paths:` ([auto-mode-config](https://code.claude.com/docs/en/auto-mode-config.md)) |
| Project thread in the cloud | the root `CLAUDE.md` | deny rules, hooks, path-specific rules, user-scope plugins ([claude-projects](https://code.claude.com/docs/en/claude-projects.md), [cloud-environments](https://code.claude.com/docs/en/cloud-environments.md)) |
| Session after a compaction | the root file again | path-scoped rules and nested `CLAUDE.md` until a matching file is read again ([context-window](https://code.claude.com/docs/en/context-window.md)) |

Plugins are activated on claude.ai for a thread, so a root `CLAUDE.md` never names `fstack:<profile>`.
A rule that must hold without condition sits at the root or in a rule without `paths:`.

## A hook on `Stop`

Exit 0 lets Claude finish. Exit 2 sends Claude back with stderr. Any other code is a broken hook.
The harness lets the stop through after 8 blocks in a row with no tool call between
([hooks-guide](https://code.claude.com/docs/en/hooks-guide.md)). A code 2 with an empty stdout and a
stderr containing "No such file" or "can't open" counts as a non-blocking error
([hooks](https://code.claude.com/docs/en/hooks.md)). `scripts/ctx-gate.sh --hook` therefore never
exits 1. It exits 2 up to the third failure in a row, then 0 with a `systemMessage`.
`stop_hook_active` is not used, a counter bounds the tries. A local session exits 0 and runs
nothing. `templates/harness/on-stop.sh` is the script, `scripts/fstack-gate.sh` finds fstack in a
fresh clone.

## fstack's own hard rules

| Rule | Mechanism today | Limit |
|---|---|---|
| No commit or push without the operator | judgment in `SKILL.md` and the profiles, plus the `ask` fragment below | an agent that keeps Bash has prose only, a plugin agent's frontmatter hooks are ignored ([sub-agents](https://code.claude.com/docs/en/sub-agents.md)) |
| No secret in a tracked file | CI: section 9 of `ctx-audit.sh` gives file and line, `ctx-gate.sh --ci` fails on a blocker | the value is never printed |
| Check settings not loosened to go green | CI: `exceptions: secret=**` is a blocker, `CODEOWNERS` covers `CODEMAP.md` | `exceptions:` lives in a file the model edits |
| Reviewer and researcher write nothing | `disallowedTools: Edit, Write, NotebookEdit` in the frontmatter | Bash stays |
| A profile launches no agent | `disallowedTools: Agent` in the frontmatter | none |
| `archives/` read only through `ctx-archaeology.sh` | judgment, optional `Read(/archives/**)` deny | the script passes the deny |
| Nothing written before the report is validated | judgment, clean git tree checked first | none |
| Checks run before Claude stops | hook: `ctx-gate.sh --hook`, never activated by fstack | opt-in, after a yes and a diff |

## Where a rule lives

| Rule | File |
|---|---|
| ask on commit and push | `~/.claude/settings.json`, never the project file: cloud sessions would wait ([blog post](https://claude.dev/blog/rethinking-claude-code-best-practices/)) |
| deny on `.env` and `archives/` | `.claude/settings.json` |
| the job and the owners | `.github/workflows/`, `CODEOWNERS` |
| required job, review, admins included | the forge's branch rules, which fstack does not set |
| one-person preference | `CLAUDE.local.md`, git-ignored |

## Fragments to paste

For `~/.claude/settings.json`, your own settings:

```json
{ "permissions": { "ask": ["Bash(git commit *)", "Bash(git push *)"] } }
```

For `.claude/settings.json` of the project, from its root:

```json
{ "permissions": { "deny": ["Read(/.env)", "Read(/.env.local)", "Read(/archives/**)"] } }
```

Last and in a single edit, because they block the edits that follow
([blog post](https://claude.dev/blog/rethinking-claude-code-best-practices/)):

```json
{ "permissions": { "deny": ["Edit(/.claude/hooks/**)", "Edit(/.claude/settings*.json)", "Edit(/scripts/check.sh)"] } }
```

The hook wiring is in `templates/harness/settings-fragment.md`, the review rules in
`templates/harness/REVIEW.md`. Rerun `/permissions` to see what applies.
