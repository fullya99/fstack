# Instructions for a claude.ai Project

Text to paste into the instructions of a Project, for a thread that starts work on this repo.
A project thread loads neither the deny rules nor the hooks of the repo, so this text and the
root `CLAUDE.md` are all it has. Fill the brackets, then paste. The text follows the Claude Code
team's own
([source](https://claude.dev/blog/rethinking-claude-code-best-practices/)).

```text
This project is for [what it covers, and in which repo].
You're done when scripts/check.sh passes and you've followed .claude/skills/verify/SKILL.md. Include the output when you report back.
[These tests and files] are off limits, because they decide what passes. If one looks wrong, or you can't reach something you need, stop and say what's blocking you instead of working around it.
Ask me before [anything that leaves the repo, like a deploy or a message]. Open a PR when you're done.
```

Adapt it to the project: no `scripts/check.sh`, name the command that proves the work. No
`verify` skill, drop that sentence. Plugins of the user scope are not there in a thread, so the
text names no `fstack:<profile>`.
