---
description: Session feedback for the fstack maintainer. Rereads the session, drafts an issue outside the repo, runs the privacy filter, shows it to you, and sends it only after your explicit yes.
argument-hint: [free note on what got in the way, optional, draft to stop at the draft]
---
Session note: $ARGUMENTS

**FEEDBACK** mode of the `fstack` skill. Load the skill, then read `references/MODE-FEEDBACK.md` in full before the first move.
Gather the facts with `bash "$SKILL/scripts/ctx-feedback.sh" --context --root .`, write the draft outside the repo, then filter it with `bash "$SKILL/scripts/ctx-feedback.sh" --check <draft> --root .`.
Show the whole draft, name the target repository `fullya99/fstack` and wait for an explicit yes. Nothing is sent before.
If the note is `draft`, stop at the draft and propose nothing to send. Any other note is what got in the way, and it comes first.
