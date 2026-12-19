#!/bin/bash
# .claude/hooks/on-stop.sh: a Stop hook for cloud sessions.
#
# Claude Code runs it every time Claude wants to stop. Exit 0 lets Claude finish, exit 2 sends it
# back with what is on standard error. Any other code is read as a broken hook, so this script
# only ever exits 0 or 2. Shape taken from the Claude Code team's own hook script
# (https://claude.dev/blog/rethinking-claude-code-best-practices/): cloud only, a counter that
# gives up after three tries, the tail of the log on standard error.
#
# It runs, in this order:
#   1. scripts/check.sh of the project, if it exists: your tests, build, lint
#   2. scripts/fstack-gate.sh --hook, if it exists: fstack's own checks, which keep their counter
#
# Wiring: templates/harness/settings-fragment.md. Nothing is wired until you paste it.

# Only in a cloud session: a hook runs outside the sandbox, on your machine it would reach everything.
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || { echo "on-stop: project folder not found" >&2; exit 0; }

dir="${TMPDIR:-/tmp}"
[ -d "$dir" ] || dir=/tmp
key="$(pwd | cksum | cut -d' ' -f1)"
tries="$dir/on-stop-tries-$key"
log="$dir/on-stop-log-$key"

if [ -f scripts/check.sh ]; then
  # Your checks pass: clear the counter, go on.
  if bash scripts/check.sh > "$log" 2>&1 < /dev/null; then
    rm -f "$tries" "$log"
  else
    # Still failing after three tries: let Claude stop, and say so.
    echo try >> "$tries"
    if [ "$(wc -l < "$tries" | tr -d ' ')" -gt 3 ]; then
      rm -f "$tries" "$log"
      echo '{"systemMessage": "scripts/check.sh is still failing after three tries"}'
      exit 0
    fi
    # Show Claude what failed, and send it back.
    echo "scripts/check.sh failed:" >&2
    tail -n 80 "$log" | tail -c 8000 >&2
    echo "If a check is wrong or you can't reach something, don't work around it. Say what's blocking you." >&2
    echo "Checks failed"
    exit 2
  fi
fi

if [ -f scripts/fstack-gate.sh ]; then
  bash scripts/fstack-gate.sh --hook
  rc=$?
  case "$rc" in 0|2) exit "$rc" ;; *) exit 0 ;; esac
fi

exit 0
