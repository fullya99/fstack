#!/usr/bin/env bash
#
# ctx-precompact.sh: PreCompact hook of the fstack plugin.
#
# Usage:
#   printf '{"trigger":"auto","cwd":"/path"}' | bash ctx-precompact.sh
#
# What Claude Code does with the output: the stdout text of a PreCompact hook becomes instructions
# for the compaction summary (code.claude.com/docs/en/hooks, read on 2026-12-19). Codex ignores
# the stdout of a PreCompact hook: the SessionStart hook (ctx-startup.sh, source compact) is the
# channel both platforms share, this one only sharpens the summary under Claude Code.
#
# It asks the summary to keep what a compaction loses most: the fstack mode in progress and its
# phase, the plan being executed, the open decisions, the files modified and not committed. The
# plans with an open box and the files not committed are read from the repository.
#
# It never blocks a compaction: it exits 0 in all cases (code 2 would cancel the compaction),
# writes no file, and prints 1,500 characters at most. Silent outside a git repository and in a
# project without a contexte:convention block: the plugin is installed for every repository,
# and a line there would cost context for nothing. Nothing is written on stderr.
#
# It reads CLAUDE_PROJECT_DIR first, then `cwd` from the event JSON on stdin (`trigger`, manual
# or auto, is not used: the instructions are the same), then the current folder.
set -f
# Never any noise on stderr, even if a tool is missing from the PATH.
exec 2>/dev/null

case "$0" in */*) DIR="${0%/*}" ;; *) DIR=. ;; esac
DIR="$(cd "$DIR" && pwd)"

BUDGET=1500
# Caps for the two lists, in characters, so the fixed text always fits in the budget.
CAP_FILES=420
CAP_PLANS=220

bytes() { # <text>: size in bytes
  printf '%s' "$1" | wc -c | tr -d ' '
  return 0
}

# <text> <budget>: the text, cut at a line boundary so that it fits in <budget> bytes.
fit() {
  local t="$1" n="$2" cut
  if [ "$(bytes "$t")" -le "$n" ]; then
    printf '%s' "$t"
    return 0
  fi
  cut="$(head -c "$n" <<<"$t")"
  # Without a line boundary, the cut could split a multi-byte character: nothing is better.
  case "$cut" in *'
'*) printf '%s' "${cut%'
'*}" ;; esac
  return 0
}

# <seconds> <command...>: runs the command under timeout when the platform has it.
bounded() {
  local s="$1"
  shift
  if command -v timeout >/dev/null 2>&1; then
    timeout "$s" "$@"
  else
    "$@"
  fi
}

# <names, one per line> <cap>: "a, b, c" within <cap> characters, then "and N more".
join_names() {
  local names="$1" cap="$2" out="" n total=0 shown=0
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    total=$((total + 1))
    # Once a name did not fit, the next ones are only counted.
    [ "$shown" -eq $((total - 1)) ] || continue
    n="${n:0:60}"
    if [ $((${#out} + ${#n} + 2)) -le "$cap" ]; then
      if [ -n "$out" ]; then out="$out, $n"; else out="$n"; fi
      shown=$((shown + 1))
    fi
  done <<END_NAMES
$names
END_NAMES
  if [ "$total" -gt "$shown" ]; then
    out="$out and $((total - shown)) more"
  fi
  printf '%s' "$out"
  return 0
}

main() {
  local input="" l c=0 cwd="" base top root v st rc nd files plist plans f text

  # The event JSON, only if there is a pipe. read -t keeps what it read when stdin stays open.
  if [ ! -t 0 ]; then
    while [ "$c" -lt 50 ]; do
      l=""
      if IFS= read -r -t 1 l; then input="$input$l"; else input="$input$l"; break; fi
      c=$((c + 1))
      case "$l" in *'}') break ;; esac
    done
  fi
  exec </dev/null
  cwd="$(grep -oE '"cwd"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' <<<"$input" | sed -n '1p' \
    | sed -e 's/^"cwd"[[:space:]]*:[[:space:]]*"//' -e 's/"$//' -e 's/\\\\/\\/g' -e 's|\\/|/|g')"

  base=""
  for c in "${CLAUDE_PROJECT_DIR:-}" "$cwd" "$PWD"; do
    if [ -n "$c" ] && [ -d "$c" ]; then base="$c"; break; fi
  done
  [ -n "$base" ] || return 0

  top="$(git -C "$base" rev-parse --show-toplevel 2>/dev/null || true)"
  [ -n "$top" ] || return 0
  root="$(cd "$top" && pwd -P)" || return 0

  CTX_ROOT="$root"
  export CTX_ROOT
  # shellcheck source=ctx-common.sh
  . "$DIR/ctx-common.sh" || return 0
  v="$(conv_version)"
  [ "$v" != 0 ] || return 0

  # Files not committed: counted, and the first ones named. git status is bounded: a huge tree
  # must not make a compaction wait.
  # A timeout or a failure is not a clean tree: the line then says the files were not counted.
  rc=0
  st="$(bounded 2 git -C "$root" status --porcelain 2>/dev/null)" || rc=$?
  nd=0
  files=""
  if [ "$rc" -eq 0 ] && [ -n "$st" ]; then
    nd="$(printf '%s\n' "$st" | wc -l | tr -d ' ')"
    # Drop the two status characters and the space that start each line.
    files="$(sed -e 's/^...//' <<<"$st")"
  fi

  # Plans with an open box: the first twenty files of plans/ only.
  plans=""
  if [ -d "$root/plans" ]; then
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      if grep -qE '^[[:space:]]*[-*] \[ \]' "$f" 2>/dev/null; then
        plans="$plans${f#"$root"/}
"
      fi
    done <<END_PLANS
$(find "$root/plans" -maxdepth 1 -type f -name '*.md' 2>/dev/null | sort | sed -n '1,20p')
END_PLANS
  fi

  text="fstack compaction notes. When you write the summary, keep:
1. The fstack mode running (brief, debrief, plan, check, setup, upgrade or feedback) and its current phase.
2. The path of the plan being executed and the task in progress."
  if [ -n "$plans" ]; then
    plist="$(join_names "$plans" "$CAP_PLANS")"
    text="$text
   Plans with an open box in this repository: $plist."
  fi
  text="$text
3. The decisions still open and the questions the user has not answered yet."
  if [ "$rc" -ne 0 ]; then
    text="$text
4. Uncommitted files not counted: git status took more than 2 seconds or failed."
  elif [ "$nd" -gt 0 ]; then
    text="$text
4. The uncommitted files ($nd): $(join_names "$files" "$CAP_FILES")."
  else
    text="$text
4. No uncommitted files at the moment."
  fi
  text="$text
The mode procedure itself is not needed in the summary: it comes back by itself or is read again from references/MODE-*.md."

  printf '%s\n' "$(fit "$text" "$BUDGET")"
  return 0
}

# Whatever happens, the hook exits 0.
main || true
exit 0
