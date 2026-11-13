#!/usr/bin/env bash
#
# audit/s01b-levels.sh: section 1b, nested levels and zones.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 1b. nested levels and zones ----------------------------------------------
# A monorepo carries several kits, each one a standalone level to debrief separately. A
# zone only carries a map, state and log stay at the root. In both cases the parent points,
# it does not absorb.
echo
echo "1b. Nested levels and zones"
SEC=1b
if [ -n "$LEVELS" ]; then
  for n in $LEVELS; do
    warn "$n carries its own kit, it is a level to audit and debrief separately: ctx-audit.sh --root $n"
    grep -q "$n" CODEMAP.md 2>/dev/null \
      || warn "$n is not cited anywhere in the root CODEMAP, the parent must point to it"
  done
else
  ok "no nested kit, a single level to maintain"
fi
if [ -n "$ZONES" ]; then
  for z in $ZONES; do
    info "zone: $z ($(count_lines "$z/CODEMAP.md") map lines$([ -f "$z/CLAUDE.md" ] && printf ', CLAUDE.md of %s lines' "$(count_lines "$z/CLAUDE.md")"))"
    grep -q "$z" CODEMAP.md 2>/dev/null \
      || warn "zone $z is not cited in the root CODEMAP, it must point to it"
  done
else
  info "no zone, the root CODEMAP carries the whole map"
fi
# A subdirectory CLAUDE.md without a map beside it: it loads when a file of the subtree is
# touched, but nothing says where the map of this zone is.
for c in $(find_pruned . -name CLAUDE.md -path './*/*' -not -path './.claude/*' | sort); do
  d="${c%/CLAUDE.md}"; d="${d#./}"
  [ -f "$d/CODEMAP.md" ] || info "$d carries a CLAUDE.md without a CODEMAP.md, a zone without a map"
done


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
