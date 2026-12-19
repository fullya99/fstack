#!/usr/bin/env bash
#
# audit/helpers.sh: measures, declared paths, markdown readers, zones and levels.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# Age in days of a date, by ctx_days_since, cached per date: hundreds of pages share a few
# dates, and each call costs three `date`. The result is in DAYS, empty when the date is
# unreadable.
AGES=""
DAYS=""
days_since() { # <YYYY-MM-DD>: sets DAYS
  DAYS=""
  [ -n "${1:-}" ] || return 0
  if list_value "$AGES" "$1"; then DAYS="$VALUE"; return 0; fi
  DAYS="$(ctx_days_since "$1")"
  AGES="$AGES$NL$1=$DAYS"
  return 0
}
# wc pads the number with spaces on BSD: arithmetic swallows them, no extra tr needed.
count_lines() { local n; n="$(wc -l < "$1")"; printf '%s\n' "$((n + 0))"; }
# Characters of a file, not bytes: in C, tr removes UTF-8 continuation bytes (0x80 to
# 0xBF), one byte per character remains. Accented docs weigh 2% less in characters, a table
# of symbols or emojis much less.
count_chars() { local n; n="$(LC_ALL=C tr -d '\200-\277' < "$1" | wc -c)"; printf '%s\n' "$((n + 0))"; }
# Same measure on standard input.
count_chars_stdin() { local n; n="$(LC_ALL=C tr -d '\200-\277' | wc -c)"; printf '%s\n' "$((n + 0))"; }

# generic measure: <file> <label> <warning> <blocker> [<blocker in characters>]
#                  [<thresholds key>] [<warning in characters>]
# A line budget does not see a file of a few very wide lines: the character threshold
# catches it. It is overridden by `seuils: car-<key>=N` (warning, the blocker follows).
measure() {
  mf="$1"; ml="$2"; ma="$3"; mb="$4"; mo="${5:-0}"; mk="${6:-$1}"; mac="${7:-0}"
  [ -f "$mf" ] || return 0
  # A deferred file is judged by the ratchet, at the end of section 10.
  deferred_of "$mk"
  if [ -n "$DEF_N" ]; then return 0; fi
  thresholds_of "$mk" "$ma" "$mb"
  ma="$THR_A"; mb="$THR_B"
  mq=0
  if [ "$mo" -gt 0 ]; then
    thresholds_of "car-$mk" "$mac" "$mo"
    mac="$THR_A"; mo="$THR_B"
    mq="$(count_chars "$mf")"
  fi
  mn="$(count_lines "$mf")"
  if [ "$mn" -gt "$mb" ]; then
    block "$ml: $mn lines, blocker threshold $mb"
  elif [ "$mo" -gt 0 ] && [ "$mq" -gt "$mo" ]; then
    block "$ml: $mq characters, blocker threshold $mo"
  elif [ "$mn" -gt "$ma" ]; then
    warn "$ml: $mn lines, warning threshold $ma"
  elif [ "$mac" -gt 0 ] && [ "$mq" -gt "$mac" ]; then
    warn "$ml: $mq characters, warning threshold $mac"
  else
    ok "$ml: $mn lines"
  fi
}

# Heading depth. GitLab is the only guide to publish a numeric split rule: beyond five
# levels, it is several topics, not one.
# A single awk for all the given files (one per line on standard input): prints
# `depth<TAB>path` for those that reach five levels, headings outside code blocks.
heading_depths() {
  local list
  list="$(cat)"
  [ -n "$list" ] || return 0
  printf '%s\n' "$list" | sed 's|^|./|' | tr '\n' '\000' | xargs -0 awk -v T="$TAB" '
    function fin() { if (f != "" && max >= 5) { sub(/^\.\//, "", f); print max T f } }
    FNR == 1 { fin(); f = FILENAME; fence = 0; max = 0 }
    /^```/ { fence = !fence; next }
    !fence && /^#+ / { n = index($0, " ") - 1; if (n > max) max = n }
    END { fin() }' 2>/dev/null || true
  return 0
}

# Path declared in the block (`docs:`, `archives:`), without the trailing /. `aucune`
# (or `non`, `-`) turns the surface off, a missing line means the default.
declared_path() { # <key> <default>
  local v
  v="$(conv_read "$1")"
  case "$v" in
    aucun|aucune|non|none|-) return 0 ;;
    '') v="$2" ;;
  esac
  v="${v%%[[:space:],]*}"
  while [ "${v%/}" != "$v" ]; do v="${v%/}"; done
  printf '%s' "$v"
  return 0
}
DOCS_DIR="$(declared_path docs docs)"
ARCH_DIR="$(declared_path archives archives)"
# Plans directory, optional key `plans:` (plans/ by default), without a leading ./
PLANS_DIR="$(declared_path plans plans)"
while [ "${PLANS_DIR#./}" != "$PLANS_DIR" ]; do PLANS_DIR="${PLANS_DIR#./}"; done
# Executed plans (section 11) are read from the output of ctx-rotation.sh --plans
# --dry-run, which takes more than a second on a repo of several dozen plans. It only
# depends on the root: it runs in the background during sections 0 to 10, and section 11
# picks up its output. The file is removed on exit, and the job stops with the script.
# Without a temporary file, section 11 runs it itself, as before.
if [ "$BUDGET_ONLY" -eq 0 ] && [ -n "$PLANS_DIR" ] && [ -d "$PLANS_DIR" ] && [ -f "$SCRIPTS_DIR/ctx-rotation.sh" ]; then
  ROT_OUT="$(mktemp "${TMPDIR:-/tmp}/ctx-audit.XXXXXX" 2>/dev/null)" || ROT_OUT=""
  if [ -n "$ROT_OUT" ]; then
    bash "$SCRIPTS_DIR/ctx-rotation.sh" --plans --dry-run --root "$ROOT" >"$ROT_OUT" 2>/dev/null 3>&- 5>&- &
    ROT_PID=$!
  fi
fi
# Formats read in French and in English, whatever `langue:` says: a project converted
# before the translation keeps French files.
RE_RESUME='la reprise|resume|handoff|hand-off|restart'
RE_BLOCK='reprise|resume|handoff|hand-off|restart'
RESUME_LABEL='Resume state'
RE_STATUS='Statut|Status'
RE_SCOPE='Port|Scope'
RE_REPLACED='Remplac|Replace|Supersed'
RE_ORIGIN='Origine|Origin'

# Directories that never count, neither in the docs nor in the project size: heavy
# generated output and the `ignorer:` key, never what .gitignore excludes. Computed once
# here, the $(exclusions_find) calls that follow read memory. Section 10 names each pruning.
exclusions_load
EXCLUDED="$(exclusions_find)"
if [ -n "$ARCH_DIR" ] && [ "$ARCH_DIR" != archives ]; then
  EXCLUDED="$EXCLUDED -not -path ./$ARCH_DIR/*"
fi
# The same list, as pruning: find no longer descends into .git, node_modules or dist at
# all instead of walking them to discard each file. On a repo of 150,000 files with
# 100,000 in .git, the walk is seven times shorter for the same list. It is derived from
# exclusions_find by exclusions_prune, a single source: each `-not -path X/*` becomes
# `-path X`. The declared archives folder, if it is not archives/, is added.
if [ -n "$ARCH_DIR" ] && [ "$ARCH_DIR" != archives ]; then
  PRUNE=( $(exclusions_prune -not -path "./$ARCH_DIR/*") )
else
  PRUNE=( $(exclusions_prune) )
fi
find_pruned() { # <start> <find tests...>: find outside the excluded directories, paths on output
  local start="$1"
  shift
  find "$start" "${PRUNE[@]}" -o "$@" -print 2>/dev/null
  return 0
}
SUBMODULES="$(submodules)"
# Exceptions, thresholds and deferrals are looked up in memory, without a subprocess per
# file. The lists and their readers live in ctx-common.sh, shared with ctx-truth.sh.
conv_lists_load

# Default thresholds of a convention file, those of BUDGET.md. DA is 0 for a file the
# budget does not know.
DA=0; DB=0
defaults_of() { # <file>: sets DA and DB
  DA=0; DB=0
  case "$1" in
    CLAUDE.md)    DA=150; DB=200 ;;
    CODEMAP.md)   DA=300; DB=400 ;;
    TODOS.md)     DA=200; DB=300 ;;
    CHANGELOG.md) DA=1000; DB=1500 ;;
    */CODEMAP.md) DA=200; DB=250 ;;
    */CLAUDE.md)  DA=40; DB=60 ;;
  esac
  if [ "$DA" -eq 0 ] && [ -n "$DOCS_DIR" ]; then
    case "$1" in "$DOCS_DIR"/*.md) DA=250; DB=300 ;; esac
  fi
  return 0
}

# Ratchet `ajourne: <file>=N@YYYY-MM-DD`: an overshoot is frozen at its value and date.
# DEF_LIST keeps `file=N` per readable entry, N empty when it is not an integer.
DEFERRED="$(conv_read ajourne)"
DEF_N=""
DEF_LIST=""
if [ -n "$DEFERRED" ]; then
  while IFS= read -r e; do
    trim "$e"; e="${TRIM#./}"
    case "$e" in *=*@*) ;; *) continue ;; esac
    trim "${e%%=*}"; name="$TRIM"
    trim "${e#*=}"; trim "${TRIM%%@*}"; val="$TRIM"
    case "$val" in ''|*[!0-9]*) val="" ;; esac
    DEF_LIST="$DEF_LIST$NL$name=$val"
  done <<EOT
$(printf '%s\n' "$DEFERRED" | tr ',' '\n')
EOT
fi
deferred_of() { # <file>: sets DEF_N (the frozen lines), empty without a readable entry
  DEF_N=""
  if list_value "$DEF_LIST" "${1#./}"; then DEF_N="$VALUE"; fi
  return 0
}

# Path without the . and .. segments, reading nothing from disk. The result is in NORM,
# not on output: a subshell per link is expensive on a big repo.
NORM=""
normalize() { # <path>
  local IFS=/ seg out=""
  for seg in $1; do
    case "$seg" in
      ''|.) ;;
      ..) case "$out" in
            ''|..|*/..) out="${out:+$out/}.." ;;
            */*) out="${out%/*}" ;;
            *) out="" ;;
          esac ;;
      *) out="${out:+$out/}$seg" ;;
    esac
  done
  NORM="$out"
  return 0
}

# A path under a never-initialized submodule does not resolve, and that is not a docs
# defect: the link is valid as soon as `git submodule update` runs.
empty_submodule() { # <normalized path>: code 0 if it is under an uninitialized submodule
  local p IFS="$NL"
  for p in $SUBMODULES; do
    case "$1" in
      "$p"|"$p"/*) if [ ! -e "$p/.git" ]; then return 0; fi ;;
    esac
  done
  return 1
}

# A markdown without its code blocks, HTML comments, code spans and indented code: what
# they contain is an example, never a link or a path of the docs.
# A block indented by four spaces or a tab only counts as code if it follows a blank line
# and does not live in a list: an indented sub-list remains docs.
# The same program serves both uses: the cleaned text of a file (links = 0), or the
# `](target)` links of several files at once, one per line `file<US>target` (links = 1).
AWK_MD='
  BEGIN { blank = 1 }
  FNR == 1 { fence = 0; com = 0; code = 0; list = 0; blank = 1 }
  /^[ \t]*```/ { fence = !fence; next }
  fence { next }
  {
    ind = ($0 ~ /^(    |\t)/)
    if ($0 ~ /^[ \t]*$/) { blank = 1; if (!code && !links) print; next }
    if (ind && (code || (blank && !list))) { code = 1; blank = 0; next }
    code = 0
    if ($0 ~ /^ ? ? ?([-*+]|[0-9]+[.)])[ \t]/) list = 1
    else if (blank && $0 ~ /^[^ \t]/) list = 0
    blank = 0
    l = $0; out = ""
    while (length(l) > 0) {
      if (com) {
        i = index(l, "-->")
        if (i == 0) { l = "" } else { l = substr(l, i + 3); com = 0 }
      } else {
        i = index(l, "<!--")
        if (i == 0) { out = out l; l = "" }
        else { out = out substr(l, 1, i - 1); l = substr(l, i + 4); com = 1 }
      }
    }
    res = ""
    while ((i = index(out, "`")) > 0) {
      rest = substr(out, i + 1)
      j = index(rest, "`")
      if (j == 0) break
      res = res substr(out, 1, i - 1)
      out = substr(rest, j + 1)
    }
    if (!links) { print res out; next }
    t = res out
    f = FILENAME; sub(/^\.\//, "", f)
    while (match(t, /\]\([^)#][^)]*\)/)) {
      print f U substr(t, RSTART + 2, RLENGTH - 3)
      t = substr(t, RSTART + RLENGTH)
    }
  }'
md_no_code() { # <file>
  awk -v links=0 "$AWK_MD" "$1" 2>/dev/null
  return 0
}
# The links of all the files of a list (one path per line on standard input), a single awk
# instead of a subprocess per file. Prints `file<US>target`.
links_all() {
  local list
  list="$(cat)"
  [ -n "$list" ] || return 0
  printf '%s\n' "$list" | sed 's|^|./|' | tr '\n' '\000' | xargs -0 awk -v links=1 -v U="$US" "$AWK_MD" 2>/dev/null || true
  return 0
}

# The relative links of a markdown, one per line, anchors and examples excluded.
links_of() { # <file>
  md_no_code "$1" | grep -oE '\]\([^)#][^)]*\)' | sed 's/^](//; s/)$//' || true
  return 0
}

# A link that does not lead to a repo path: a scheme (http:, https:, mailto:, tel:,
# ftp:, sms:...), a scheme-relative link (//cdn.example.com/x.js), a bare anchor, a
# template placeholder. The scheme has at least two letters, so as not to take a Windows
# path for a scheme. `http-api.md` is a file, not a scheme.
RE_SCHEME='^[A-Za-z][A-Za-z0-9+.-]+:'
external_link() { # <link>: code 0 if it is not a repo path
  case "$1" in
    '#'*|//*|*'<'*|*'{{'*) return 0 ;;
  esac
  if [[ "$1" =~ $RE_SCHEME ]]; then return 0; fi
  return 1
}

# The target of a markdown link: `[a](x.md "title")` points to x.md, the title is not part
# of it. The result is in TARGET, anchor removed.
SQ="'"
TARGET=""
link_target() { # <text between parentheses>
  local l="$1"
  case "$l" in
    *' "'*) l="${l%% \"*}" ;;
    *" $SQ"*) l="${l%% "$SQ"*}" ;;
  esac
  TARGET="${l%%#*}"
  return 0
}

# Pages reached from the index by links, three hops at most.
pages_reached() { # <index> -> one path per line
  local front="$1" all="$1" next f dir link target i=0
  while [ "$i" -lt 3 ] && [ -n "$front" ]; do
    next=""
    while IFS= read -r f; do
      [ -f "$f" ] || continue
      dir="$(dirname "$f")"
      while IFS= read -r link; do
        [ -n "$link" ] || continue
        if external_link "$link"; then continue; fi
        link_target "$link"; target="$TARGET"
        [ -n "$target" ] || continue
        normalize "$dir/$target"
        target="$NORM"
        case "$target" in *.md) ;; *) continue ;; esac
        if grep -qxF "$target" <<<"$all"; then continue; fi
        all="$all
$target"
        next="${next:+$next
}$target"
      done <<EOT2
$(links_of "$f")
EOT2
    done <<EOT
$front
EOT
    front="$next"
    i=$((i + 1))
  done
  printf '%s\n' "$all"
  return 0
}

# Are CLAUDE.md and AGENTS.md already linked? Symbolic link in either direction, or an
# `@AGENTS.md` line in CLAUDE.md.
agents_linked() {
  if [ -L CLAUDE.md ] || [ -L AGENTS.md ]; then
    if [ CLAUDE.md -ef AGENTS.md ]; then return 0; fi
  fi
  if grep -qE '^[[:space:]]*@(\./)?AGENTS\.md[[:space:]]*$' CLAUDE.md 2>/dev/null; then return 0; fi
  return 1
}

# The file that really carries the rules when CLAUDE.md is only a redirect: its target if
# it is a symbolic link, the first import if it contains only imports. Empty when CLAUDE.md
# carries its own rules or does not exist.
claude_redirect() {
  local others first
  [ -f CLAUDE.md ] || return 0
  if [ -L CLAUDE.md ]; then
    readlink CLAUDE.md
    return 0
  fi
  others="$(grep -m1 -vE '^[[:space:]]*(@[^[:space:]]+[[:space:]]*)?$' CLAUDE.md || true)"
  first="$(grep -m1 -E '^[[:space:]]*@' CLAUDE.md || true)"
  if [ -z "$others" ] && [ -n "$first" ]; then
    first="${first#"${first%%[![:space:]]*}"}"
    first="${first#@}"
    printf '%s\n' "${first%%[[:space:]]*}"
  fi
  return 0
}
CLAUDE_REDIRECT="$(claude_redirect)"

# An obvious test value in a test file: the fixture of a leak scanner, not a key that
# leaked. Both conditions together, a real value in a test file is still reported.
fake_secret() { # <git grep line: path:line:content>
  local path="${1%%:*}" content
  case "/$path" in
    */tests/*|*/test/*|*/__tests__/*|*/fixtures/*|*/spec/*|*/test_*|*_test.*|*.test.*|*.spec.*) ;;
    *) return 1 ;;
  esac
  content="${1#*:}"; content="${content#*:}"
  grep -qiE 'factice|fake|dummy|example|exemple|placeholder|changeme|redacted|xxxx|0000|(.)\1\1\1\1\1\1' <<<"$content"
}

# markdown doc files, outside archives and dependencies
docs_md() {
  find_pruned . -name '*.md' | sed 's|^\./||' | sort
}

# A log is a markdown with dated entries. The CHANGELOG carries the format the block
# declares, or the one `log_detect` finds. The other logs of the docs are read as
# `## ...YYYY-MM-DD`, the most common format.
RE_DATE_TITLE="$(log_pattern date-titre)"
LOG_RE=""
log_pattern_of() { # <file>: sets LOG_RE, empty if the log has no recognized format
  if [ "$1" = CHANGELOG.md ]; then
    LOG_RE="$(log_pattern "$(log_detect CHANGELOG.md)")"
  else
    LOG_RE="$RE_DATE_TITLE"
  fi
  return 0
}
count_dated_entries() { # <file> -> number of dated entries
  log_pattern_of "$1"
  if [ -n "$LOG_RE" ]; then grep -cE "$LOG_RE" "$1" 2>/dev/null || true; else echo 0; fi
  return 0
}

# Length of the "Resume state" block: from the heading that contains "resume" (or the
# French "reprise") to the next level-2 heading.
resume_block_lines() { # <TODOS.md> -> number of lines, 0 if absent
  awk -v re="$RE_BLOCK" 'BEGIN{n=0; inside=0}
       /^## /{ if (inside) exit; if (tolower($0) ~ re) inside=1 }
       inside{n++}
       END{print n}' "$1" 2>/dev/null || echo 0
}

# Longest section of a markdown, in lines, with its heading.
section_max() { # <file> -> "N heading"
  awk '/^## /{ if (t != "") print n, t; t=$0; n=0 } { n++ } END{ if (t != "") print n, t }' "$1" 2>/dev/null \
    | sort -rn | sed -n '1p'
}

# The entries of a log in file order, one line "N heading" each.
log_entries() { # <file>
  local f="$1" total
  log_pattern_of "$f"
  [ -n "$LOG_RE" ] || return 0
  total="$(awk 'END{print NR}' "$f")"
  grep -nE "$LOG_RE" "$f" 2>/dev/null | awk -F: -v total="$total" '
    { n = $1; t = substr($0, length($1) + 2)
      if (p) print n - p, pt
      p = n; pt = t }
    END { if (p) print total - p + 1, pt }' || true
  return 0
}

# Longest entry of a log, in lines.
longest_entry() { # <file> -> "N heading"
  log_entries "$1" | sort -rn | sed -n '1p'
  return 0
}

# The page headers, read in one go: one awk for all of them instead of a head and two grep
# per page. One line per page, `path<US>status<US>date<US>scope`: the status line within
# the first six lines, the first date it carries, the scope line within the first eight.
# An empty page has no line, the caller handles it separately.
page_headers() { # <pages, one per line, on standard input>
  local list
  list="$(cat)"
  [ -n "$list" ] || return 0
  printf '%s\n' "$list" | sed 's|^|./|' | tr '\n' '\000' \
    | xargs -0 awk -v rs="$RE_STATUS" -v rp="$RE_SCOPE" -v U="$US" '
        function fin() { if (f != "") { sub(/^\.\//, "", f); print f U st U da U po } }
        FNR == 1 { fin(); f = FILENAME; st = ""; da = ""; po = "" }
        FNR <= 6 && st == "" && $0 ~ rs {
          st = $0
          if (match($0, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) da = substr($0, RSTART, RLENGTH)
        }
        FNR <= 8 && po == "" && $0 ~ rp { po = $0 }
        END { fin() }' 2>/dev/null || true
  return 0
}

# The review date of each page, read in one go like page_headers. One line per page,
# `path<US>date`: the date that follows `reviewed on` (`relue le`, `relu le`) in the status
# line within the first six lines, empty when the line has none. This is not the date of
# `checked on`, which page_headers returns. An empty page has no line.
page_review_dates() { # <pages, one per line, on standard input>
  local list
  list="$(cat)"
  [ -n "$list" ] || return 0
  printf '%s\n' "$list" | sed 's|^|./|' | tr '\n' '\000' \
    | xargs -0 awk -v rs="$RE_STATUS" -v U="$US" '
        function fin() { if (f != "") { sub(/^\.\//, "", f); print f U da } }
        FNR == 1 { fin(); f = FILENAME; da = ""; seen = 0 }
        FNR <= 6 && !seen && $0 ~ rs {
          seen = 1
          if (match($0, /([Rr]eviewed on|[Rr]elue? le) +[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) {
            t = substr($0, RSTART, RLENGTH)
            da = substr(t, length(t) - 9)
          }
        }
        END { fin() }' 2>/dev/null || true
  return 0
}

# The pages the debrief rereads, one line `path<TAB>reason` each, nothing else on standard
# output. Reasons, in this order of precedence: `touched` (changed in the working tree, never
# when the folder is not a git repository), `never` (no `reviewed on` date), `stale` (a
# `reviewed on` date older than $STALENESS days). An ADR is never redated, it is superseded:
# it only comes out with `all`, which also lists every other page with the reason `all`.
review_list() { # [all]
  local all="${1:-}" pages empties dates touched f d reason
  [ -n "$DOCS_DIR" ] && [ -d "$DOCS_DIR" ] || return 0
  pages="$(find "$DOCS_DIR" -name '*.md' -not -name 'README.md' 2>/dev/null | sort)"
  [ -n "$pages" ] || return 0
  empties="$(find "$DOCS_DIR" -name '*.md' -not -name 'README.md' -empty 2>/dev/null | sort)"
  touched=""
  if git rev-parse --git-dir >/dev/null 2>&1; then
    touched="$(git status --porcelain -uall -- "$DOCS_DIR" 2>/dev/null | sed -e 's/^...//' -e 's/.* -> //' || true)"
  fi
  dates="$(printf '%s\n' "$pages" | page_review_dates)"
  {
    while IFS="$US" read -r f d; do
      [ -n "$f" ] || continue
      printf '%s%s%s\n' "$f" "$US" "$d"
    done <<EOT
$dates
EOT
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      printf '%s%s\n' "$f" "$US"
    done <<EOT
$empties
EOT
  } | while IFS="$US" read -r f d; do
    if [ -n "$EXCEPTIONS" ] && exception_of fiche "$f"; then continue; fi
    reason=""
    if page_is_adr "$f"; then
      [ -n "$all" ] || continue
    fi
    case "$NL$touched$NL" in *"$NL$f$NL"*) reason=touched ;; esac
    if [ -z "$reason" ] && ! page_is_adr "$f"; then
      if [ -z "$d" ]; then
        reason=never
      else
        days_since "$d"
        if [ -n "$DAYS" ] && [ "$DAYS" -gt "$STALENESS" ]; then reason=stale; fi
      fi
    fi
    [ -n "$reason" ] || reason="$all"
    [ -n "$reason" ] || continue
    printf '%s\t%s\n' "$f" "$reason"
  done | LC_ALL=C sort
  return 0
}

echo "=============================================="
echo " Context audit: $(basename "$ROOT")"
echo " $TODAY"
echo "=============================================="

PROFILE="$(conv_read profil)"
DECLARED_SIZE="$(conv_read taille)"
BLOCK_V="$(conv_version)"

# Zones: a CODEMAP.md alone in a subdirectory, with no TODOS or CHANGELOG beside it. A
# standalone level carries the three pillars.
LEVELS=""
ZONES=""
for c in $(find_pruned . -name CODEMAP.md -path './*/*' | sort); do
  d="${c%/CODEMAP.md}"; d="${d#./}"
  grep -q '{{' "$c" 2>/dev/null && continue
  if [ -f "$d/TODOS.md" ] && [ -f "$d/CHANGELOG.md" ]; then
    LEVELS="$LEVELS $d"
  else
    ZONES="$ZONES $d"
  fi
done

# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
