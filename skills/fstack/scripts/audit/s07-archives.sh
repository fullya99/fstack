#!/usr/bin/env bash
#
# audit/s07-archives.sh: section 7, archive consistency.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 7. archive consistency ---------------------------------------------------
# Four defects proven on a test repo, none was seen before: the index searched by base
# name, a replacement that no longer resolves, an archive recreated as a living file at the
# same path, and the index itself never measured or reread.
echo
echo "7. Archives"
SEC=7
if [ -n "$ARCH_DIR" ] && [ -d "$ARCH_DIR" ]; then
  nb=0
  # A single awk reads the header of all archives, the loop no longer launches anything per
  # file: on 250 archives, a dozen head and grep each cost 2.7 s. One record per file,
  # fields separated by US: the path, the ARCHIVE header present in the first 6 lines, the
  # backtick paths of the "Replaced by" line then of the "Origin" line (separated by RS_), a
  # rotation or a judgment said in prose in the first 8 lines, the number of lines read. The
  # index is read once: a path has no newline, searching the text is searching line by line.
  ARCH_INDEX=""
  if [ -f "$ARCH_DIR/README.md" ]; then ARCH_INDEX="$(cat "$ARCH_DIR/README.md")"; fi
  ARCH_REC="$(find "$ARCH_DIR" -name '*.md' -not -name 'README.md' 2>/dev/null | sort | awk -v remp="$RE_REPLACED" -v orig="$RE_ORIGIN" '
    function tokens(s,   t, r) {
      r = ""
      while (match(s, /`[^`]+`/)) {
        t = substr(s, RSTART + 1, RLENGTH - 2)
        r = r (r == "" ? "" : "\036") t
        s = substr(s, RSTART + RLENGTH)
      }
      return r
    }
    $0 != "" {
      f = $0; n = 0; e6 = 0; rot = 0; rem = ""; ori = ""; vrem = 0; vori = 0
      while ((getline l < f) > 0) {
        n++
        if (n > 8) continue
        if (n <= 6 && (index(l, "ARCHIV") > 0 || tolower(l) ~ /^[[:space:]]*>.*archiv/)) e6 = 1
        if (!vrem && l ~ remp) { vrem = 1; rem = l }
        if (!vori && l ~ orig) { vori = 1; ori = l }
        if (l !~ orig && l !~ remp && tolower(l) ~ /rotation|jugement|volontaire|deliber|intentionn|judg(e)?ment|on purpose/) rot = 1
      }
      close(f)
      printf "%s\037%d\037%s\037%s\037%d\037%d\n", f, e6, tokens(rem), tokens(ori), rot, n
    }')"
  while IFS="$US" read -r f e6 targets origins rotation nread; do
    [ -n "$f" ] || continue
    nb=$((nb + 1))
    # A judgment already made, written in `exceptions: archive=<path>`
    if [ -n "$EXCEPTIONS" ] && exception_of archive "$f"; then continue; fi
    # The header is written in capitals or not: a quote at the top that talks about
    # archive is enough. An "archive" word in the text does not count.
    if [ "$e6" -eq 0 ]; then
      warn "$f: no ARCHIVE header"
    fi
    # Index searched by FULL PATH. By base name, a name present in the "Replaced by" column
    # of another line was enough to pass.
    if [ -f "$ARCH_DIR/README.md" ]; then
      case "$ARCH_INDEX" in *"$f"*) ;; *) warn "$f: missing from the index $ARCH_DIR/README.md" ;; esac
    fi
    # Does the replacement still resolve? It is the field that gives the header its value,
    # and it rots silently.
    if [ -n "$targets" ]; then
      while IFS= read -r target; do
        case "$target" in *' '*|*aucun*|*none*|*'<'*|*'{{'*|'') continue ;; esac
        # A path carries a / and does not end with a /. "SKILL.md" or "references/" name a
        # part of a package, not a repo file.
        case "$target" in */) continue ;; esac
        case "$target" in */*) : ;; *) continue ;; esac
        [ -e "$target" ] || warn "$f: its replacement $target no longer exists"
      done <<EOT3
${targets//$RS_/$NL}
EOT3
    fi
    # A living file at the same path as the origin: two truths face to face, one of them
    # marked false.
    orig="${origins//$RS_/$NL}"
    # A rotation or a judgment written in prose in the header (deliberate recreation): the
    # coexistence is already settled, the warning would come back at every audit saying
    # nothing. The `Origin:` and `Replaced by:` lines do not count: they carry paths, and
    # `docs/modules/rotation.md` is not a judgment.
    # A summary placed by ctx-rotation.sh --plans (via ctx-archive.sh --summary) carries the
    # plan-resume marker: the living file is the expected gesture, not a recreation.
    summary=0
    if [ -n "$orig" ] && [ -f "$orig" ] && grep -qF 'plan-resume' "$orig"; then summary=1; fi
    if [ -n "$orig" ] && [ -e "$orig" ] && [ "$rotation" -eq 0 ] && [ "$summary" -eq 0 ]; then
      warn "$f: $orig also exists as a living file. An archive recreated at the same path leaves two truths face to face"
    fi
    # Size of an archive file. Wikipedia archive bots cap a page at 200 KB, for the same
    # reason: beyond that nobody digs, they suffer.
    # awk counts a last line without a newline that wc does not count: wc decides as soon
    # as awk goes over the threshold.
    if [ "$nread" -gt 1500 ]; then
      n="$(count_lines "$f")"
      if [ "$n" -gt 1500 ]; then warn "$f: $n lines. Beyond 1500 an archive is split, by month or by topic"; fi
    fi
  done <<EOT
$ARCH_REC
EOT
  # The index is the ONLY archive file that is really read, in archaeology. It was neither
  # measured nor reread, and it carried a false claim for 25 days.
  if [ -f "$ARCH_DIR/README.md" ]; then
    measure "$ARCH_DIR/README.md" "index $ARCH_DIR/README.md" 250 400
    while IFS= read -r p; do
      # Template placeholders are not paths.
      case "$p" in *'<'*|*'{{'*|*'>'*) continue ;; esac
      case "$p" in "$ARCH_DIR"/*) [ -e "$p" ] || warn "archive index: $p does not exist" ;; esac
    done <<EOT
$(grep -oE '`[^`]+`' "$ARCH_DIR/README.md" 2>/dev/null | tr -d '`' | sort -u || true)
EOT
  fi
  [ "$nb" -eq 0 ] && info "archives empty" || info "$nb archived item(s)"
  info "to look something up there: ctx-archaeology.sh <pattern>, never a bare grep"
elif [ -z "$ARCH_DIR" ]; then
  info "the block declares archives: aucune, nothing to check here"
fi


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
