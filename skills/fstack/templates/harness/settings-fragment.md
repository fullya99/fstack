# Settings fragments to paste

fstack writes no settings file. It prints these fragments, you paste them, and `/permissions` and
`/hooks` show what applies. Why, the limits of each rule and where it lives:
`references/HARD-RULES.md`. Deny and ask rules apply at once, in every mode.

## The Stop hook, in `.claude/settings.json` of the project

Runs `.claude/hooks/on-stop.sh` every time Claude wants to stop. The script does nothing outside
a cloud session. Exit 0 lets Claude finish, exit 2 sends it back with stderr, any other code is a
broken hook ([hooks guide](https://code.claude.com/docs/en/hooks-guide.md)). Claude Code lets the
stop through after 8 blocks in a row with no tool call between.

```json
{
  "hooks": {
    "Stop": [{
      "hooks": [{
        "type": "command",
        "command": "bash",
        "args": ["${CLAUDE_PROJECT_DIR}/.claude/hooks/on-stop.sh"]
      }]
    }]
  }
}
```

If `.claude/settings.json` already has a `hooks` key, add the `Stop` entry to it, do not replace
the key. Check with `/hooks`.

## Ask before a commit or a push, in `~/.claude/settings.json` (yours)

Not in the repo: a cloud session would sit there waiting for you.

```json
{ "permissions": { "ask": ["Bash(git commit *)", "Bash(git push *)"] } }
```

## Deny what you cannot undo, in `.claude/settings.json` of the project

Paths follow gitignore: `/.env` is the project root, `.env` any folder. `Write(...)` never
matches, `Edit(...)` does.

```json
{ "permissions": { "deny": ["Read(/.env)", "Read(/.env.local)", "Read(/archives/**)"] } }
```

## Protect the checks, last and in a single edit

These block the edits that follow, your own session included, so paste them once everything
else is in place.

```json
{ "permissions": { "deny": ["Edit(/.claude/hooks/**)", "Edit(/.claude/settings*.json)", "Edit(/scripts/check.sh)"] } }
```

Sources: [permissions](https://code.claude.com/docs/en/permissions.md) and the
[blog post](https://claude.dev/blog/rethinking-claude-code-best-practices/).
