#!/usr/bin/env bash
#
# audit/out.sh: report machinery: text or JSON output, warn, block, ok, info.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# In --json mode, standard output carries only the final list: all readable text
# goes to /dev/null, the list leaves through descriptor 3.
if [ "$JSON" -eq 1 ]; then
  exec 3>&1 1>/dev/null
fi

# In text mode, the report is written to a temporary file and only comes out at the end,
# through aggregate_output: the total of each warning nature is needed before printing the
# first one. The output is flushed on exit, including on an error or a signal, so that a
# run stopped halfway shows what was already said. Without a temporary file, the report is
# printed as is, without aggregation.
AGG_TMP=""
ROT_OUT=""
ROT_PID=""
final_output() {
  [ -z "$ROT_PID" ] || kill "$ROT_PID" 2>/dev/null || true
  [ -z "$ROT_OUT" ] || rm -f "$ROT_OUT"
  if [ -n "$AGG_TMP" ]; then
    exec 1>&5 5>&-
    aggregate_output < "$AGG_TMP" || true
    rm -f "$AGG_TMP"
  fi
  return 0
}
trap final_output EXIT
if [ "$JSON" -eq 0 ]; then
  AGG_TMP="$(mktemp "${TMPDIR:-/tmp}/ctx-audit.XXXXXX" 2>/dev/null)" || AGG_TMP=""
  if [ -n "$AGG_TMP" ]; then exec 5>&1 1>"$AGG_TMP"; fi
fi

TODAY="$(ctx_today)"
WARNINGS=0
BLOCKERS=0
SEC=""
JSON_RAW=""
TAB="$(printf '\t')"

# Warnings accumulate raw (section, level, file, message separated by the unit
# separator, one warning per record separator) and are escaped all at once at the end, in
# a single awk. One subprocess per field and per warning cost six milliseconds a warning,
# two seconds for three hundred. LC_ALL=C: a Latin-1 file name is an invalid UTF-8 byte
# sequence, and the BSD sed on macOS rejects the line. In C, a byte stays a byte. Control
# characters are removed, the tab becomes \t, the newline a space.
US="$(printf '\037')"
RS_="$(printf '\036')"
# The nature of a warning: its message without paths or numbers. Two warnings of the same
# nature say the same thing about different files ("no status header"). A word is a path
# if it carries a / or ends with a common file extension. awk source, shared by the JSON
# output and by the text aggregation.
NATURE_AWK='
function nature(m,   n, i, t, r, a) {
  n = split(m, a, " ")
  r = ""
  for (i = 1; i <= n; i++) {
    t = a[i]
    if (t ~ /\// || t ~ /^[`"\047(]*[A-Za-z0-9_.-]+\.(md|sh|json|jsonl|txt|yml|yaml|js|mjs|cjs|ts|py|toml|html|xml|csv|cfg|conf)[`"\047),.:;]*$/) continue
    gsub(/[0-9]+/, "", t)
    if (t == "") continue
    r = r (r == "" ? "" : " ") t
  }
  sub(/^[:,; ]+/, "", r)
  return r
}
'

json_output() { # <raw warnings>: the JSON list on standard output
  printf '%s' "$1" | LC_ALL=C awk "$NATURE_AWK"'BEGIN { RS = "\036"; FS = "\037"; n = 0 }
    function rep(s, de, par,   o, i) {
      o = ""
      while ((i = index(s, de)) > 0) { o = o substr(s, 1, i - 1) par; s = substr(s, i + length(de)) }
      return o s
    }
    function esc(s) {
      gsub(/\n/, " ", s)
      gsub(/[\001-\010\013-\037]/, "", s)
      s = rep(s, "\\", "\\\\")
      s = rep(s, "\"", "\\\"")
      return rep(s, "\t", "\\t")
    }
    NF >= 4 {
      m = $4
      for (k = 5; k <= NF; k++) m = m $k
      if (n++) printf ",\n"
      # nature before message: ctx-startup.sh reads the message by cutting everything after
      # `"message":"` up to the end of the line.
      printf "{\"section\":\"%s\",\"level\":\"%s\",\"file\":\"%s\",\"nature\":\"%s\",\"message\":\"%s\"}", esc($1), esc($2), esc($3), esc(nature(m)), esc(m)
    }
    END { if (n) printf "\n" }'
  return 0
}

# Aggregation of repetitive warnings, on the readable text only. Beyond 5 warnings of the
# same nature in a section, the first 3 are printed as is and one line says how many more
# follow. A blocker is never aggregated, the summary and the JSON list keep every warning:
# only the display is condensed. The filter reads the whole output, it needs the total of
# each nature before printing the first one.
aggregate_output() { # reads the report text on standard input
  LC_ALL=C awk "$NATURE_AWK"'
    { L[NR] = $0 }
    END {
      for (i = 1; i <= NR; i++) {
        if (L[i] ~ /^[0-9]+b?\. /) { sec = L[i]; sub(/ .*/, "", sec) }
        if (substr(L[i], 1, 6) == "  [!] ") {
          K[i] = sec SUBSEP nature(substr(L[i], 7))
          T[K[i]]++
        }
      }
      for (i = 1; i <= NR; i++) {
        if (!(i in K)) { print L[i]; continue }
        k = K[i]; V[k]++
        if (T[k] <= 5 || V[k] <= 3) print L[i]
        if (T[k] > 5 && V[k] == 3) {
          n = k; sub(/^[^\034]*\034/, "", n)
          printf "  [!] ... and %d more of the same nature (%s)\n", T[k] - 3, n
        }
      }
    }'
  return 0
}

# The file a warning points at: what comes before " : ", or the first word if it
# looks like a path. Empty when the message does not point at a file.
file_of_message() { # <message>
  local m="$1" t
  case "$m" in
    *": "*) t="${m%%: *}"
            case "$t" in *" "*) ;; *) printf '%s' "$t"; return 0 ;; esac ;;
  esac
  t="${m%% *}"
  case "$t" in *[.,/]*) printf '%s' "${t%,}" ;; esac
  return 0
}

report() { # <level> <message> [<file>]
  local fic="${3:-}"
  WARNINGS=$((WARNINGS + 1))
  [ "$1" = blocker ] && BLOCKERS=$((BLOCKERS + 1))
  if [ "$JSON" -eq 1 ]; then
    [ -n "$fic" ] || fic="$(file_of_message "$2")"
    JSON_RAW="$JSON_RAW$SEC$US$1$US$fic$US$2$RS_"
  fi
  return 0
}
warn()  { printf '  [!] %s\n' "$1"; report warning "$@"; }
block() { printf '  [!!] %s\n' "$1"; report blocker "$@"; }
ok()    { printf '  [ok] %s\n' "$1"; }
info()  { printf '  ... %s\n' "$1"; }

# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
