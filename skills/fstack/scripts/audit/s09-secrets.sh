#!/usr/bin/env bash
#
# audit/s09-secrets.sh: section 9, secrets, light heuristic.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 9. secrets, light heuristic ----------------------------------------------
echo
echo "9. Secrets"
SEC=9
# The report gives a file and a line, never the value: a log, a CI output or a pasted report
# must not carry the secret it is warning about.
# Outside a git repo `git grep` reads nothing: say so instead of a green that looked at nothing.
IN_GIT=0
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then IN_GIT=1; fi

# `exceptions: secret=<pattern>` names what the audit does not redo. A pattern that covers
# everything (`**`, `*`, nothing at all) is no judgment, it switches the check off in a file
# the controlled agent writes: it is a blocker and it is not honored. So is any pattern with
# no letter and no digit outside a bracket expression (`?*`, `*.*`, `[!x]*`): it names no path.
SEC_WIDE=""
SEC_EXC=""
if [ -n "$EXC_LIST" ]; then
  while IFS= read -r _e; do
    case "$_e" in secret=*) ;; *) continue ;; esac
    _p="${_e#secret=}"
    _core="$(printf '%s' "$_p" | sed 's/\[[^]]*\]//g')"
    case "$_core" in
      *[A-Za-z0-9]*) SEC_EXC="$SEC_EXC$NL$_p" ;;
      *) SEC_WIDE="$_e" ;;
    esac
  done <<EOT
$EXC_LIST
EOT
fi
if [ -n "$SEC_WIDE" ]; then
  block "exceptions: ${SEC_WIDE:-secret=} covers every file, so it silences the secrets check everywhere. It is not honored: name a path, as in secret=tests/fixtures/**" "$(conv_find)"
fi
secret_excepted() { # <path>: code 0 if a bounded `exceptions: secret=<pattern>` covers it
  local path="${1#./}" pattern IFS="$NL"
  for pattern in $SEC_EXC; do
    [ -n "$pattern" ] || continue
    # in a case, * also covers /
    # shellcheck disable=SC2254
    case "$path" in $pattern) return 0 ;; esac
  done
  return 1
}

# Two shapes: a quoted value after `:` or `=`, anywhere on the line, and the `KEY=value` of
# an env file or a shell script, quoted or not, from the start of the line. Upper or lower
# case. The unquoted form wants the key at the start of the line and a value that is not a
# reference (`$VAR`, a path), otherwise prose and code would cry wolf.
RE_SECRET_Q='(api[_-]?key|secret|token|password|passwd)[[:space:]]*[:=][[:space:]]*["'"'"'][A-Za-z0-9_/+-]{16,}'
RE_SECRET_ENV='^[[:space:]]*(export[[:space:]]+)?[A-Za-z0-9_.-]*(api[_-]?key|secret|token|password|passwd)[A-Za-z0-9_.-]*[[:space:]]*=[[:space:]]*["'"'"']?[A-Za-z0-9_+-][A-Za-z0-9_/+.=-]{15,}'
# The skip is on the path alone, and only for a skill's own templates/ and references/: a
# secret under src/templates/, or a line that merely mentions "references/", is still seen.
# The line of an `exceptions:` entry is a path, not a secret.
SUSPECT="$(git grep -InEi -e "$RE_SECRET_Q" -e "$RE_SECRET_ENV" \
           -- . 2>/dev/null | awk -F: '
             { p = $1; c = $0; sub(/^[^:]*:[^:]*:/, "", c) }
             p ~ /\.(example|sample)$/ || p ~ /\.(example|sample)\./ { next }
             p ~ /(^|\/)skills\/[^\/]+\/(templates|references)\// { next }
             p ~ /^(templates|references)\// { next }
             c ~ /^[ \t]*exceptions:/ { next }
             { print }' || true)"
# Two judgments are not redone at every audit: the paths of `exceptions: secret=<path>`,
# and the obvious test value in a test file (fixture of a leak scanner).
FILTERED=""
if [ -n "$SUSPECT" ]; then
  while IFS= read -r l; do
    if secret_excepted "${l%%:*}"; then continue; fi
    if fake_secret "$l"; then continue; fi
    FILTERED="$FILTERED$l
"
  done <<EOT
$SUSPECT
EOT
fi
if [ -n "$FILTERED" ]; then
  # File and line only: the third field on is the value.
  HITS="$(printf '%s' "$FILTERED" | cut -d: -f1,2 | awk '!seen[$0]++')"
  FIRST="$(printf '%s\n' "$HITS" | sed -n '1,5p' | cut -d: -f1 | awk '!seen[$0]++' | tr '\n' ',' | sed 's/,$//; s/,/, /g')"
  warn "values that look like secrets in tracked files: $FIRST" "${FIRST%%,*}"
  printf '%s\n' "$HITS" | sed -n '1,5p' | sed 's/^/       /'
fi

# An environment file tracked by git has already left the machine: every clone carries it.
# The .env.example family is the documented way to show the shape, it is not reported.
ENV_FOUND=""
if [ "$IN_GIT" -eq 1 ]; then
  while IFS= read -r _f; do
    [ -n "$_f" ] || continue
    if secret_excepted "$_f"; then continue; fi
    ENV_FOUND="$ENV_FOUND$_f
"
  done <<EOT
$(git ls-files -- . 2>/dev/null | awk -F/ '
    { b = $NF }
    b !~ /^\.env($|\.)/ { next }
    b ~ /\.(example|sample|template|dist|defaults)$/ { next }
    $0 ~ /(^|\/)skills\/[^\/]+\/(templates|references)\// { next }
    $0 ~ /^(templates|references)\// { next }
    { print }' || true)
EOT
fi
if [ -n "$ENV_FOUND" ]; then
  ENV_NAMES="$(printf '%s' "$ENV_FOUND" | sed -n '1,5p' | tr '\n' ',' | sed 's/,$//; s/,/, /g')"
  warn "environment file(s) tracked by git: $ENV_NAMES. Every clone carries what they hold: untrack them (git rm --cached), ignore them, and rotate what they held" "${ENV_NAMES%%,*}"
fi

if [ -n "$FILTERED" ] || [ -n "$ENV_FOUND" ]; then
  :
elif [ "$IN_GIT" -eq 0 ]; then
  info "not a git repo, tracked files cannot be listed: secrets not checked"
else
  ok "nothing suspect in tracked files"
fi

# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
