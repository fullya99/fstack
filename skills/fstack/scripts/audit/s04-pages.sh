#!/usr/bin/env bash
#
# audit/s04-pages.sh: section 4, state of the docs pages.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 4. state of the docs/ pages ----------------------------------------------
echo
echo "4. Pages $DOCS_DIR/"
SEC=4
if [ -n "$DOCS_DIR" ] && [ -d "$DOCS_DIR" ]; then
  NB_PAGES=0
  NEVER_REVIEWED=0
  NEVER_LIST=""
  DOCS_INDEX="$DOCS_DIR/README.md"
  REACHED=""
  INDEX_TXT=""
  if [ -f "$DOCS_INDEX" ]; then
    REACHED="$(pages_reached "$DOCS_INDEX")"
    INDEX_TXT="$(cat "$DOCS_INDEX")"
  fi
  # The awk returns nothing for an empty page: it is handled afterwards, like a missing header.
  PAGE_LIST="$(find "$DOCS_DIR" -name '*.md' -not -name 'README.md' 2>/dev/null | sort)"
  EMPTY_PAGES="$(find "$DOCS_DIR" -name '*.md' -not -name 'README.md' -empty 2>/dev/null | sort)"
  while IFS="$US" read -r f header vdate scope; do
    [ -n "$f" ] || continue
    NB_PAGES=$((NB_PAGES + 1))
    # A judgment already made, written in `exceptions: fiche=<path>`
    if [ -n "$EXCEPTIONS" ] && exception_of fiche "$f"; then continue; fi
    if [ -z "$header" ]; then
      warn "$f: no status header"
      continue
    fi
    case "$header" in
      *"🔴"*) warn "$f: marked obsolete, move to archives/ now" ;;
      *"🟡"*) warn "$f: marked to verify" ;;
    esac
    # `, reviewed on <date>` (`relue le`) follows `checked on <date>` after an adversarial
    # review. Its absence means never reviewed.
    # An ADR is never redated, it is superseded: it is not counted.
    case "$header" in
      *[Rr]eviewed\ on*|*[Rr]elue\ le*|*[Rr]elu\ le*) ;;
      *) if ! page_is_adr "$f"; then
           NEVER_REVIEWED=$((NEVER_REVIEWED + 1))
           NEVER_LIST="$NEVER_LIST$f$NL"
         fi ;;
    esac
    if [ -z "$vdate" ]; then
      warn "$f: header without a verification date"
    else
      days_since "$vdate"; d="$DAYS"
      if [ -n "$d" ] && [ "$d" -gt "$STALENESS" ]; then
        warn "$f: verified $d days ago (threshold $STALENESS)"
      fi
    fi
    # does the scope overlap a modified file? A page verified today has already been
    # reread, reporting it would make noise at every debrief. And an ADR is never redated,
    # it is superseded, so its scope does not need watching.
    case "$f" in *fecisions/*|*decisions/*|*/adr/*) scope="" ;; esac
    if [ -n "$scope" ] && [ "${NB_CHANGED:-0}" -gt 0 ] && [ "${vdate:-}" != "$TODAY" ]; then
      while IFS= read -r p; do
        prefix="${p%%\**}"
        prefix="${prefix%/}"
        [ -n "$prefix" ] || continue
        if grep -q "^$prefix" <<<"$CHANGED"; then
          warn "$f: its scope ($p) has moved, reread the page"
          break
        fi
      done <<EOT2
$(printf '%s' "$scope" | grep -oE '`[^`]+`' | tr -d '`' || true)
EOT2
    fi
    # indexed? Cited in the index by name, or reached from it by links, three hops at most
    # (root index, zone sub-index, page).
    base="${f##*/}"
    if [ -f "$DOCS_INDEX" ]; then
      case "$INDEX_TXT" in *"$base"*) ;; *)
        case "$NL$REACHED$NL" in *"$NL$f$NL"*) ;; *)
          warn "$f: missing from the index $DOCS_INDEX" ;;
        esac ;;
      esac
    fi
  done <<EOT
$(printf '%s\n' "$PAGE_LIST" | page_headers)
EOT
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    NB_PAGES=$((NB_PAGES + 1))
    if [ -n "$EXCEPTIONS" ] && exception_of fiche "$f"; then continue; fi
    warn "$f: no status header"
  done <<EOT
$EMPTY_PAGES
EOT
  [ "$NB_PAGES" -eq 0 ] && info "no page yet" \
                        || info "$NB_PAGES page(s) examined"
  [ "$NEVER_REVIEWED" -eq 0 ] || info "$(unreviewed_line "$NEVER_REVIEWED" "$NEVER_LIST")"
fi


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
