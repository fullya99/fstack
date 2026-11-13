#!/usr/bin/env bash
#
# audit/s06-links.sh: section 6, dead relative links.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 6. dead relative links ---------------------------------------------------
echo
echo "6. Dead links"
SEC=6
dead=0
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


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
