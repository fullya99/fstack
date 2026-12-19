#!/usr/bin/env bash
#
# audit/s03-scope.sh: section 3, scope modified since the last log entry.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 3. modified scope --------------------------------------------------------
echo
echo "3. Scope changed since the last CHANGELOG entry"
SEC=3
# A shallow clone has no history before its cut: its oldest commit looks like it touched every
# file, so reading the log would report every scope as moved. The log is skipped there and the
# section says so, the working tree is still read.
SHALLOW=0
if [ "$(git rev-parse --is-shallow-repository 2>/dev/null || true)" = true ]; then SHALLOW=1; fi
CHANGED="$( { git status --porcelain -uall 2>/dev/null | sed 's/^...//' ;
             if [ "$SHALLOW" -eq 1 ]; then
               :
             elif [ -n "$CL_DATE" ]; then
               # Explicit time: a bare date is completed with the current time,
               # and the list of touched files would vary by the second.
               git log --since="${CL_DATE}T00:00:00" --name-only --pretty=format: 2>/dev/null
             else
               git log -20 --name-only --pretty=format: 2>/dev/null
             fi ; } | grep -v '^$' | sort -u || true)"
NB_CHANGED="$(printf '%s\n' "$CHANGED" | grep -c . || true)"
if [ "$SHALLOW" -eq 1 ]; then
  info "shallow clone: the history before its cut is missing, so the files touched since the last CHANGELOG entry cannot be listed. Only the working tree is read, and a page whose scope moved is not reported"
fi
if [ "${NB_CHANGED:-0}" -eq 0 ]; then
  [ "$SHALLOW" -eq 1 ] || ok "nothing changed"
else
  info "$NB_CHANGED file(s) touched"
  head -15 <<<"$CHANGED" | sed 's/^/       /'
  [ "$NB_CHANGED" -gt 15 ] && printf '       ... and %s more\n' "$((NB_CHANGED - 15))"
fi


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
