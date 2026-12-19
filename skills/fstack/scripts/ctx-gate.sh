#!/usr/bin/env bash
#
# ctx-gate.sh: a gate on fstack's own checks, for a CI job (--ci) and for a Stop hook (--hook).
# It runs ctx-audit.sh in text mode and ctx-truth.sh --strict from the project root
# (CLAUDE_PROJECT_DIR, else the current folder). It never runs the project's own tests.
#
# Usage:
#   bash ctx-gate.sh --ci
#   bash ctx-gate.sh --hook [--local]
#
# --ci    : prints the report on standard output. Exit 1 if the audit has a blocker (a line
#           `[!!]`) or ctx-truth.sh finds a false claim or fails, else 0. A plain warning
#           does not fail. On a shallow clone it says so and does not count what needs the
#           git history.
# --hook  : for a Stop hook. Exit 0 without running anything unless CLAUDE_CODE_REMOTE is
#           `true` or --local is given. Else runs the same checks. If they pass, the attempt
#           counter is erased and the exit is 0. If they fail, the counter grows: up to the
#           third failure in a row, the blocker lines then the last lines of the report (80
#           lines and 8000 characters at most in all) go to standard error, one fixed line to
#           standard output, and the exit is 2. At the fourth, the counter is erased, a
#           {"systemMessage": ...} goes to standard output and the exit is 0. Never 1, a usage
#           error included. The counter does not rely on stop_hook_active. It lives in
#           ${TMPDIR:-/tmp}, named after the project path.
#
# A usage error exits 64 outside --hook, and 0 with --hook.
# No set -e: a hook must not die on an unexpected status. set -f for the same reason as the
# audit, a scope like `src/**` is not a glob.
set -uf

SCRIPTS_DIR="$(cd "$(dirname "$0")" && pwd)"

MODE=""
LOCAL=0
BAD=""
HOOK_ASKED=0
for arg in "$@"; do
  case "$arg" in
    --hook)    HOOK_ASKED=1 ;;
  esac
done

usage() { sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; }

for arg in "$@"; do
  case "$arg" in
    --ci)       if [ -n "$MODE" ] && [ "$MODE" != ci ]; then BAD="--ci and --hook together"; fi
                MODE=ci ;;
    --hook)     if [ -n "$MODE" ] && [ "$MODE" != hook ]; then BAD="--ci and --hook together"; fi
                MODE=hook ;;
    --local)    LOCAL=1 ;;
    -h|--help)  usage; exit 0 ;;
    *)          BAD="unknown option: $arg" ;;
  esac
done
[ -n "$BAD" ] || [ -n "$MODE" ] || BAD="a mode is needed: --ci or --hook"

if [ -n "$BAD" ]; then
  echo "ctx-gate.sh: $BAD" >&2
  if [ "$HOOK_ASKED" -eq 1 ]; then exit 0; fi
  exit 64
fi

# A hook outside the cloud does nothing: the project's own session runs its own checks.
if [ "$MODE" = hook ] && [ "${CLAUDE_CODE_REMOTE:-}" != true ] && [ "$LOCAL" -eq 0 ]; then
  exit 0
fi

ROOT="${CLAUDE_PROJECT_DIR:-$(pwd)}"

# The checks. REPORT holds the text, BLOCKERS the count, TRUTH_RC the status of ctx-truth.sh.
# GATE_RC: 0 pass, 1 fail, 3 the checks could not run (missing root, audit refusing to run).
REPORT=""
BLOCKERS=0
SHALLOW=0
GATE_RC=0
run_checks() {
  local audit_out audit_rc truth_out truth_rc tmp
  if [ ! -d "$ROOT" ]; then
    REPORT="Root not found: $ROOT"
    GATE_RC=3
    return 0
  fi
  ROOT="$(cd "$ROOT" && pwd)"
  if [ "$(git -C "$ROOT" rev-parse --is-shallow-repository 2>/dev/null)" = true ]; then
    SHALLOW=1
  fi
  audit_out="$(bash "$SCRIPTS_DIR/ctx-audit.sh" --root "$ROOT" 2>&1)"
  audit_rc=$?
  if [ "$audit_rc" -ne 0 ]; then
    REPORT="$audit_out${NL_}ctx-audit.sh could not run (exit $audit_rc)"
    GATE_RC=3
    return 0
  fi
  # A shallow clone has no history: what the audit derives from it is not counted. Those
  # lines stay in the report.
  if [ "$SHALLOW" -eq 1 ]; then
    BLOCKERS="$(printf '%s\n' "$audit_out" | command grep -E '^  \[!!\] ' | command grep -vc 'has moved' || true)"
  else
    BLOCKERS="$(printf '%s\n' "$audit_out" | command grep -cE '^  \[!!\] ' || true)"
  fi
  case "$BLOCKERS" in ''|*[!0-9]*) BLOCKERS=0 ;; esac
  truth_out="$(bash "$SCRIPTS_DIR/ctx-truth.sh" --root "$ROOT" --strict 2>&1)"
  truth_rc=$?
  REPORT="$audit_out${NL_}${NL_}$truth_out"
  if [ "$SHALLOW" -eq 1 ]; then
    REPORT="$REPORT${NL_}${NL_}fstack gate: shallow clone, the findings that depend on the git history are not counted"
  fi
  case "$truth_rc" in
    0) ;;
    1) GATE_RC=1 ;;
    *) REPORT="$REPORT${NL_}ctx-truth.sh could not run (exit $truth_rc)"; GATE_RC=3 ;;
  esac
  if [ "$GATE_RC" -eq 0 ] && [ "$BLOCKERS" -gt 0 ]; then GATE_RC=1; fi
  return 0
}
NL_='
'

if [ "$MODE" = ci ]; then
  run_checks
  printf '%s\n' "$REPORT"
  case "$GATE_RC" in
    0) echo "fstack gate: pass" ; exit 0 ;;
    *) echo "fstack gate: fail ($BLOCKERS blocker(s), checks status $GATE_RC)"; exit 1 ;;
  esac
fi

# --- hook ---------------------------------------------------------------------------------
# Whatever happens below, the exit is 0 or 2: a hook that exits otherwise is a broken hook.
hook() {
  local dir key counter n
  run_checks
  dir="${TMPDIR:-/tmp}"
  [ -d "$dir" ] || dir=/tmp
  key="$(printf '%s' "$ROOT" | cksum | cut -d' ' -f1)"
  counter="$dir/fstack-gate-$(basename "$ROOT" | tr -c 'A-Za-z0-9._-' '_')-$key"
  if [ "$GATE_RC" -eq 3 ]; then
    # The gate could not run: it says so and lets the stop through, it does not trap Claude.
    printf '%s\n' "$REPORT" | tail -n 5 >&2
    return 0
  fi
  if [ "$GATE_RC" -eq 0 ]; then
    rm -f "$counter"
    return 0
  fi
  n="$(cat "$counter" 2>/dev/null || true)"
  case "$n" in ''|*[!0-9]*) n=0 ;; esac
  n=$((n + 1))
  if [ "$n" -ge 4 ]; then
    rm -f "$counter"
    printf '{"systemMessage": "fstack gate: the checks still fail after 3 attempts (%s blocker(s)). The stop goes through. Run ctx-audit.sh and ctx-truth.sh to see them."}\n' "$BLOCKERS"
    return 0
  fi
  printf '%s\n' "$n" > "$counter" 2>/dev/null || true
  # The blocker lines first (they can sit at the head of a long report), then the tail, all of it
  # inside 80 lines and 8000 characters. The tail drops the blocker lines already printed.
  local head_part tail_part nb hb
  # awk reads the whole report: a reader that leaves early at the end of a pipe breaks it.
  head_part="$(printf '%s\n' "$REPORT" | awk '/^  \[!!\] / {
    l = substr($0, 1, 200)
    if (n < 40 && c + length(l) + 1 <= 4000) { print l; c += length(l) + 1; n++ }
  }')"
  nb=0; [ -z "$head_part" ] || nb="$(printf '%s\n' "$head_part" | wc -l | tr -d ' ')"
  hb="$(printf '%s\n' "$head_part" | wc -c | tr -d ' ')"
  [ "$nb" -gt 0 ] || hb=0
  tail_part="$(printf '%s\n' "$REPORT" | command grep -vE '^  \[!!\] ' | tail -n $((80 - nb)) | tail -c $((8000 - hb - 1)))"
  [ -z "$head_part" ] || printf '%s\n' "$head_part" >&2
  printf '%s\n' "$tail_part" >&2
  echo "fstack gate: the checks fail, the report is on standard error."
  return 2
}

( hook )
rc=$?
case "$rc" in
  0|2) exit "$rc" ;;
  *)   exit 0 ;;
esac
