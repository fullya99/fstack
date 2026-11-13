#!/usr/bin/env bash
#
# audit/s09-secrets.sh: section 9, secrets, light heuristic.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 9. secrets, light heuristic ----------------------------------------------
echo
echo "9. Secrets"
SEC=9
# Outside a git repo `git grep` reads nothing: say so instead of a green that looked at nothing.
IN_GIT=0
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then IN_GIT=1; fi
# The skip is on the path alone, and only for a skill's own templates/ and references/: a
# secret under src/templates/, or a line that merely mentions "references/", is still seen.
SUSPECT="$(git grep -InE '(api[_-]?key|secret|token|password|passwd)[[:space:]]*[:=][[:space:]]*["'"'"'][A-Za-z0-9_/+-]{16,}' \
           -- . 2>/dev/null | awk -F: '
             { p = $1 }
             p ~ /\.(example|sample)$/ || p ~ /\.(example|sample)\./ { next }
             p ~ /(^|\/)skills\/[^\/]+\/(templates|references)\// { next }
             p ~ /^(templates|references)\// { next }
             { print }' || true)"
# Two judgments are not redone at every audit: the paths of `exceptions: secret=<path>`,
# and the obvious test value in a test file (fixture of a leak scanner).
FILTERED=""
if [ -n "$SUSPECT" ]; then
  while IFS= read -r l; do
    if [ -n "$EXCEPTIONS" ] && exception_of secret "${l%%:*}"; then continue; fi
    if fake_secret "$l"; then continue; fi
    FILTERED="$FILTERED$l
"
  done <<EOT
$SUSPECT
EOT
fi
if [ -n "$FILTERED" ]; then
  FIRST="$(printf '%s' "$FILTERED" | sed -n '1,5p' | cut -d: -f1 | sort -u | tr '\n' ',' | sed 's/,$//; s/,/, /g')"
  warn "values that look like secrets in tracked files: $FIRST" "${FIRST%%,*}"
  printf '%s' "$FILTERED" | sed -n '1,5p' | sed 's/^/       /'
elif [ "$IN_GIT" -eq 0 ]; then
  info "not a git repo, tracked files cannot be listed: secrets not checked"
else
  ok "nothing suspect in tracked files"
fi

# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
