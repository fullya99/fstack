#!/usr/bin/env bash
#
# ctx-audit.sh: drift report between the documentation and reality, and
# context budget measurement.
#
# The script reports, it fixes nothing and it does not judge. You decide.
# Usage:
#   bash ctx-audit.sh [--root <path>] [--staleness <days>] [--strict] [--budget] [--json]
#   bash ctx-audit.sh [--root <path>] --review-list [--all] [--staleness <days>]
#
# --budget: runs only section 10, the budget measurement: sizes, resume cost,
#           ratchet. Fast, for the debrief and the startup hook.
# --strict: exits with code 1 if at least one warning is left (useful in CI).
# --json  : a JSON list on standard output, one object per warning
#           {"section","level","file","nature","message"}, and nothing else.
# --review-list: one line `path<TAB>reason` per docs/ page to reread, and nothing else on
#           standard output. Reason: touched (changed in the working tree), never (no
#           `reviewed on` date) or stale (older than --staleness days, 120 by default).
#           ADRs only with --all, which lists every page, reason `all` when none other.
#
# set -f: without it, a scope like `src/auth/**` would be expanded by the shell
# when read, and files would be compared instead of the pattern.
set -euf

# Shared library, loaded before the cd to the audited root.
SCRIPTS_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPTS_DIR/ctx-common.sh"

ROOT=""
STALENESS=120
STRICT=0
BUDGET_ONLY=0
JSON=0
REVIEW_LIST=0
REVIEW_ALL=0

while [ $# -gt 0 ]; do
  case "$1" in
    --root)       needs_value "$1" $#; ROOT="$2"; shift 2 ;;
    --staleness)  needs_value "$1" $#; needs_integer "$1" "$2"; STALENESS="$2"; shift 2 ;;
    --strict)     STRICT=1; shift ;;
    --budget)     BUDGET_ONLY=1; shift ;;
    --json)       JSON=1; shift ;;
    --review-list) REVIEW_LIST=1; shift ;;
    --all)        REVIEW_ALL=1; shift ;;
    -h|--help)    sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

CALL_DIR="$(pwd)"
ROOT_INFERRED=0
if [ -z "$ROOT" ]; then
  ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
  ROOT_INFERRED=1
fi
[ -d "$ROOT" ] || { echo "Root not found: $ROOT" >&2; exit 2; }
ROOT="$(cd "$ROOT" && pwd)"
cd "$ROOT"

# The block is read once here. The conv_read calls that follow, including inside $(...), come
# from memory: otherwise each call starts a find, a grep and an awk.
conv_load

[ "$REVIEW_ALL" -eq 0 ] || [ "$REVIEW_LIST" -eq 1 ] || { echo "--all needs --review-list" >&2; exit 2; }

# A block newer than these scripts: refuse to run rather than misread it.
scripts_version || exit 1

# The audit is cut into parts, sourced here in order and in this shell: they share the
# counters, the block lists and what an earlier section measured. A part is a section of
# the report, its number is in its name.
part() { # <name>
  # shellcheck source=/dev/null
  . "$SCRIPTS_DIR/audit/$1.sh"
}

# The review list is handled before `part out`, which redirects standard output to a file:
# only the list leaves on standard output. helpers.sh prints the report banner when sourced,
# so it is sourced with its output discarded. No section runs, no background job starts.
if [ "$REVIEW_LIST" -eq 1 ]; then
  US="$(printf '\037')"
  TODAY="$(ctx_today)"
  BUDGET_ONLY=1
  ROT_OUT=""
  ROT_PID=""
  part helpers >/dev/null
  if [ "$REVIEW_ALL" -eq 1 ]; then review_list all; else review_list; fi
  exit 0
fi

part out
part helpers

if [ "$BUDGET_ONLY" -eq 0 ]; then
  part s00-terrain
  part s01-kit
  part s01b-levels
  part s02-freshness
  part s03-scope
  part s04-pages
  part s05-modules
  part s06-links
  part s07-archives
  part s08-markers
  part s09-secrets
fi

# The budget section always runs: --budget keeps it alone, for the debrief and the hook.
part s10-budget

if [ "$BUDGET_ONLY" -eq 0 ]; then
  part s11-hygiene
  part s12-harness
fi

# --- summary ------------------------------------------------------------------
echo
echo "=============================================="
if [ "$WARNINGS" -eq 0 ]; then
  echo " No warnings. The docs and the repo agree, and everything fits its budget."
else
  echo " $WARNINGS warning(s), of which $BLOCKERS blocker(s). Each one ends with a fix,"
  echo " a move to archives/, or a rotation. A blocker is not deferred."
fi
echo "=============================================="

if [ "$JSON" -eq 1 ]; then
  if [ -z "$JSON_RAW" ]; then
    printf '[]\n' >&3
  else
    { printf '[\n'; json_output "$JSON_RAW"; printf ']\n'; } >&3
  fi
fi

if [ "$STRICT" -eq 1 ] && [ "$WARNINGS" -gt 0 ]; then exit 1; fi
exit 0
