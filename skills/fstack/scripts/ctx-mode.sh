#!/usr/bin/env bash
#
# ctx-mode.sh: prints the text of a mode's procedure, references/MODE-<MODE>.md.
#
# Under Claude Code, each /fstack:<mode> command injects this output into its body when it is
# rendered. A rendered command comes back after a compaction that happens in the process that ran
# it, so the procedure does too, without the file being copied anywhere. Elsewhere, or after a
# resume in another process, the file is read directly and this script is not needed.
#
# The script finds the file from its own folder, no environment variable. It writes no file.
# It always exits 0: a failing injected command aborts the whole command, so an unknown mode or
# a missing file prints one line that says to read the file instead.
#
# Usage:
#   bash ctx-mode.sh <mode>      mode: brief, check, debrief, feedback, plan, setup, upgrade
#
set -uf

MODE="${1:-}"
# Only letters, digits and dashes reach the file name: no path can be built from the argument.
CLEAN="$(printf '%s' "$MODE" | tr -cd 'A-Za-z0-9-' | tr '[:lower:]' '[:upper:]')"

HERE="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
FILE="$HERE/../references/MODE-$CLEAN.md"

if [ -n "$CLEAN" ] && [ -f "$FILE" ] && [ -r "$FILE" ]; then
  cat "$FILE" 2>/dev/null || true
else
  printf 'The procedure is not available here. Read references/MODE-%s.md in full before the first move.\n' \
    "${CLEAN:-<MODE>}"
fi
exit 0
