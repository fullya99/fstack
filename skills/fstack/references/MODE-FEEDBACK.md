# MODE-FEEDBACK: turn a session into a report the maintainer can use

> **The contract**: you turn a session of fstack use into feedback the maintainer can act on,
> and nothing about the operator's project leaks. Nothing is sent without the operator's explicit
> yes. This mode edits no file of the project and does not replace a debrief.

Argument: a free note from the operator about what got in the way, optional. `draft` stops at
the draft: propose nothing to send. The main session writes it, a sub-agent has not seen the session.

Steps: 1 gather, 2 draft, 3 filter, 4 show and ask, 5 send.

## 1. Gather

Reread the session: what was run, what answered, where you had to work around. Then the header facts:

```bash
bash "$SKILL/scripts/ctx-feedback.sh" --context --root .
```

It prints the fstack version, OS, bash, git, convention version, profile and file count. Write
nothing from memory: each point ties to a command run in this session or to a line read.

**Observable**: you have the facts block, and each candidate point names its command or its line.

## 2. Draft, outside the repo

```bash
DRAFT="$(mktemp -d)/feedback.md"
```

Never a tracked file, never inside the project. Sections, in this order: Context, Bugs and snags,
Usage difficulties, Proposals, What worked well. Drop an empty section.

- Every point is numbered, opens with one bold sentence as a title, and ends with its provenance
  in parentheses: `(measured)` when the command ran in this session, `(deduced, not run)` otherwise.
- A bug gives the command, what it answered, what was expected.
- The project is described by type and size, never by name: "a local infrastructure lab in
  PowerShell, about forty files".
- Issue title: `Session feedback: <one line>`.
- Language: the operator's.

**Observable**: `$DRAFT` exists outside the repo, `git status -s` shows nothing new, and no point
lacks a provenance mark.

## 3. Filter

```bash
bash "$SKILL/scripts/ctx-feedback.sh" --check "$DRAFT" --root .
```

Exit codes: 0 nothing found, 1 lines to review, 2 bad usage. Each flagged line, by family
(`email`, `ip`, `home-path`, `secret`, `host`, `user`, `project`, `url`), is rewritten or
justified. Run again until 0, or until every remaining line is justified to the operator.

The filter does not know what is private to the operator: a client name, an internal product
name. Reread the draft with that eye before showing it.

**Observable**: exit 0, or a list of remaining lines, each with its reason.

## 4. Show and ask

Show the whole draft in the chat, with the lines the filter flagged and what was done about each.
Ask for the go, naming the public repository it will land in (`fullya99/fstack`). Without an
explicit yes, nothing leaves. A yes for one draft does not cover an edited version: show it again.

With the argument `draft`, stop here and propose nothing to send.

**Observable**: the operator's reply is a yes to this exact text, quoted back in one line.

## 5. Send

Look for a duplicate first:

```bash
gh issue list -R fullya99/fstack --search "<keywords>" --state all --limit 10
```

An issue on the same point exists: propose a comment on it rather than a new issue. Otherwise:

```bash
gh issue create -R fullya99/fstack --title "Session feedback: <one line>" --body-file "$DRAFT"
```

Without `gh` or without authentication (`gh auth status` fails): give the draft and the address
`https://github.com/fullya99/fstack/issues/new`, the operator pastes it.

**Observable**: you hand back the URL of the created issue or comment, or the draft and the
address when the operator sends it by hand.
