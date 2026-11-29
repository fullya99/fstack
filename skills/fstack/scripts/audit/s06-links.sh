#!/usr/bin/env bash
#
# audit/s06-links.sh: section 6, dead relative links.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 6. dead relative links ---------------------------------------------------
echo
echo "6. Dead links"
SEC=6
dead=0
# The source file of each dead link, one per line: counted by folder after the loop.
DEAD_FILES=""
# Code blocks, HTML comments, code spans and indented code are removed before looking for
# links: what they show is an example, not a docs link.
while IFS="$US" read -r f link; do
  [ -n "$link" ] || continue
  case "$f" in */*) dir="${f%/*}" ;; *) dir=. ;; esac
  # skip external links and template placeholders
  if external_link "$link"; then continue; fi
  link_target "$link"; target="$TARGET"
  [ -n "$target" ] || continue
  case "$target" in URL|url|LIEN|lien|link|chemin|path) continue ;; esac
  normalize "$dir/$target"
  norm="$NORM"
  # A judgment already made, written in `exceptions: lien=<path>`. It covers the target as
  # written, the target from the root, or the page that carries the link.
  if [ -n "$EXCEPTIONS" ]; then
    if exception_of lien "$target" || exception_of lien "$norm" || exception_of lien "$f"; then continue; fi
  fi
  if [ ! -e "$dir/$target" ] && [ ! -e "$target" ]; then
    if empty_submodule "$norm"; then continue; fi
    warn "$f: dead link to $target"
    dead=$((dead + 1))
    DEAD_FILES="$DEAD_FILES$f$NL"
  else
    # A link that resolves INTO the archives is a defect of another kind: the link works,
    # and it sends the reader to false or cold content. The convention forbids it, and
    # nothing saw it.
    if [ -n "$ARCH_DIR" ]; then
      case "$norm" in
        "$ARCH_DIR"/*|*/"$ARCH_DIR"/*)
          warn "$f: links to the archive $target. A living page does not cite an archive, remove the link or reword it as prose"
          dead=$((dead + 1)) ;;
      esac
    fi
  fi
done <<EOT
$(docs_md | links_all)
EOT
[ "$dead" -eq 0 ] && ok "no broken relative link"

# Many dead links from one folder are usually copies of third-party pages. From 5 of them,
# one line gives the count and the exception to paste. The text aggregation hides all but
# the first three warnings, so without this line the reader has no lead. The links are
# counted per folder and per ancestor, the DEEPEST folder that reaches 5 is proposed, and the
# links it covers are not counted again for its ancestors: a folder is proposed above only
# for 5 links of its own. Never the root, never the docs folder of the project (its dead
# links are defects, not copies). Not a warning, the dead links are already counted.
if [ "$dead" -ge 5 ]; then
  while IFS="$TAB" read -r n d; do
    [ -n "$d" ] || continue
    # A name that the glob or the list would misread cannot be proposed as is.
    case "$d" in *[,\[\]*?\"]*) continue ;; esac
    if [ -n "$EXCEPTIONS" ]; then
      info "$n dead links come from files under $d/. If they are copies you do not maintain, add lien=$d/** to the exceptions: line of the contexte:convention block"
    else
      info "$n dead links come from files under $d/. If they are copies you do not maintain, add this line to the contexte:convention block: exceptions: lien=$d/**"
    fi
  done <<EOT
$(printf '%s' "$DEAD_FILES" | awk -v min=5 -v t="$TAB" -v docs="$DOCS_DIR" '
  $0 == "" { next }
  {
    F[$0]++
    p = $0
    while ((i = match(p, /\/[^\/]*$/)) > 1) {
      p = substr(p, 1, i - 1)
      if (!(p in D)) { q = p; D[p] = gsub(/\//, "/", q) + 1; if (D[p] > maxd) maxd = D[p] }
    }
  }
  END {
    for (k = maxd; k >= 1; k--)
      for (d in D) {
        if (D[d] != k) continue
        n = 0
        for (f in F) if (!(f in cov) && index(f, d "/") == 1) n += F[f]
        if (n < min || d == docs) continue
        print n t d
        for (f in F) if (index(f, d "/") == 1) cov[f] = 1
      }
  }' | LC_ALL=C sort -t "$TAB" -k2)
EOT
fi

# A block of TODOS.md cited by its title in CLAUDE.md or AGENTS.md, a title that changed
# since. A citation is a quoted or backticked text (straight or curly quotes, guillemets)
# stuck to the whole word block, bloc or section (plural too) on a line that names TODOS.md:
# `<citation> block` or `block <citation>`, with at most one linking word between (the, of,
# le, du). Any other quoted text of the line is ignored. Both sides are compared in lower
# case, without accents or emoji (non-ASCII bytes dropped), a citation matching if it is a
# part of a heading of TODOS.md (a title often carries a date). A citation of the resume
# block (RE_BLOCK: reprise, resume, handoff...) is met by any heading that matches RE_BLOCK.
# Not taken: raw text with a / or .md, shorter than 4 letters, only digits, the bare word
# block, and for backticks anything that looks like code (= : ( / .) unless it has a space
# or starts with a capital then lower case. This keeps false alarms rare, it does not rule
# them out: a quoted phrase stuck to the word can still be a plain sentence. The silencer
# is `exceptions: lien=TODOS.md#*` (or `lien=TODOS.md#<citation>`, or `lien=CLAUDE.md`).
# Better to miss a case than to report a citation that is fine.
if [ -f TODOS.md ]; then
  cite_files=""
  [ ! -f CLAUDE.md ] || cite_files="CLAUDE.md"
  if [ -f AGENTS.md ] && ! { [ -f CLAUDE.md ] && [ CLAUDE.md -ef AGENTS.md ]; }; then
    cite_files="$cite_files AGENTS.md"
  fi
  # $cite_files holds fixed names, the split is wanted (set -f is on).
  # shellcheck disable=SC2086
  while IFS="$US" read -r f cite; do
    [ -n "$cite" ] || continue
    if [ -n "$EXCEPTIONS" ]; then
      if exception_of lien "TODOS.md#$cite" || exception_of lien "$f"; then continue; fi
    fi
    warn "$f: cites the TODOS.md block \"$cite\" but no heading of TODOS.md contains it. The block was renamed or removed: update the citation, or if it is not a block title add lien=TODOS.md#* to the exceptions: line"
  done <<EOT
$(if [ -n "$cite_files" ]; then LC_ALL=C awk -v U="$US" -v re="$RE_BLOCK" '
  function norm(s) {
    gsub(/[^\001-\177]/, "", s)
    s = tolower(s)
    gsub(/[[:space:]]+/, " ", s)
    sub(/^[^a-z0-9]+/, "", s)
    sub(/[^a-z0-9]+$/, "", s)
    return s
  }
  function skip(line) { # fences and HTML comments: examples, not citations
    if (line ~ /^[[:space:]]*(```|~~~)/) { fence = !fence; return 1 }
    if (fence) return 1
    if (incom) { if (line ~ /-->/) incom = 0; return 1 }
    if (line ~ /<!--/ && line !~ /-->/) { incom = 1; return 1 }
    return 0
  }
  function cites(line, q,   t, raw, c, key, found, h, off, s, n, pre, post, lo) {
    t = line; off = 0
    while (match(t, q "[^" q "]+" q)) {
      s = RSTART; n = RLENGTH
      raw = substr(t, s + 1, n - 2)
      pre = tolower(substr(line, 1, off + s - 1))
      post = tolower(substr(t, s + n))
      off += s + n - 1
      t = substr(t, s + n)
      # stuck to the word: `block "X"` or `"X" block`, one linking word at most
      if (pre !~ /(^|[^a-z])(blocks?|blocs?|sections?)[[:space:]]+([^[:space:]]+[[:space:]]+)?$/ &&
          post !~ /^[[:space:]]+([^[:space:]]+[[:space:]]+)?(blocks?|blocs?|sections?)([^a-z]|$)/) continue
      if (raw ~ /\.md|\//) continue
      if (q == "`") {
        if (raw ~ /[=:(.]/) continue
        if (raw !~ / / && raw !~ /^[A-Z][a-z]/) continue
      }
      c = norm(raw)
      if (length(c) < 4 || c ~ /^[0-9 ]+$/ || c ~ /^(block|bloc|section|blocks|blocs|sections)$/) continue
      key = FILENAME SUBSEP c
      if (key in seen) continue
      seen[key] = 1
      found = 0
      if (c ~ re) { for (h in heads) if (h ~ re) { found = 1; break } }
      if (!found) for (h in heads) if (index(h, c) > 0) { found = 1; break }
      if (!found) { sub(/^[ #]+/, "", raw); print FILENAME U raw }
    }
  }
  FNR == 1 { fence = 0; incom = 0 }
  FILENAME == "TODOS.md" { if (!skip($0) && $0 ~ /^##+ /) heads[norm($0)] = 1; next }
  { if (skip($0)) next }
  /TODOS\.md/ && tolower($0) ~ /(^|[^a-z])(blocks?|blocs?|sections?)([^a-z]|$)/ {
    l = $0
    gsub(/\342\200\234|\342\200\235|\302\253|\302\273/, "\"", l)
    cites(l, "\""); cites(l, "`")
  }' TODOS.md $cite_files 2>/dev/null || true; fi)
EOT
fi


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
