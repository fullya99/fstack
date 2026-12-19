#!/usr/bin/env bash
#
# audit/s00-terrain.sh: section 0, what the project already carries.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 0. terrain ---------------------------------------------------------------
# What the project already carries. A new project has nothing, an existing one often has
# docs filed some other way, and sometimes another agent convention that would make a
# second source of truth. We graft onto what exists, we do not drop empty templates next
# to it.
echo
echo "0. Terrain"
SEC=0

KIT_COMPLETE=1
for f in CODEMAP.md TODOS.md CHANGELOG.md; do
  [ -f "$f" ] || KIT_COMPLETE=0
done

# Documentation already present, outside the kit
DOC_DIRS=""
for d in docs doc documentation wiki .claude/docs notes; do
  [ -d "$d" ] && DOC_DIRS="$DOC_DIRS $d"
done
ADR_DIRS=""
for d in adr docs/adr doc/adr docs/decisions docs/architecture/decisions; do
  [ -d "$d" ] && ADR_DIRS="$ADR_DIRS $d"
done
ROOT_MD="$(find . -maxdepth 1 -name '*.md' 2>/dev/null | sed 's|^\./||' \
  | grep -vE '^(CODEMAP|TODOS|CHANGELOG|CLAUDE|AGENTS|README|MEMORY)\.md$' | sort || true)"

[ -n "$DOC_DIRS" ] && info "existing documentation:$DOC_DIRS"
[ -n "$ADR_DIRS" ] && info "existing decisions:$ADR_DIRS"
if [ -n "$ROOT_MD" ]; then
  # One file name per line in ROOT_MD: split on purpose, one argument each, back on one line.
  # shellcheck disable=SC2086
  info "markdown at the root, outside the kit: $(printf '%s ' $ROOT_MD)"
  [ "$KIT_COMPLETE" -eq 0 ] && info "  each has an owner in the convention, see references/PROJECT-PROFILES.md"
fi

# Competing agent conventions. Two sources of truth always diverge, and nothing says so
# when it happens.
COMPETING=""
for c in AGENTS.md GEMINI.md .cursorrules .clinerules .windsurfrules CONVENTIONS.md \
         .github/copilot-instructions.md .cursor/rules memory-bank .roo; do
  [ -e "$c" ] && COMPETING="$COMPETING $c"
done
if [ -n "$COMPETING" ]; then
  for c in $COMPETING; do
    case "$c" in
      AGENTS.md)
        # The project instructions are CLAUDE.md or, failing that, .claude/CLAUDE.md. A
        # .claude/CLAUDE.md that imports @../AGENTS.md links the two like the root one. A
        # relative import resolves from the file that holds it: @AGENTS.md and @./AGENTS.md
        # there point at .claude/AGENTS.md, not at the root one.
        DIR_CLAUDE=""
        if [ -f CLAUDE.md ]; then DIR_CLAUDE=CLAUDE.md; elif [ -f .claude/CLAUDE.md ]; then DIR_CLAUDE=.claude/CLAUDE.md; fi
        if [ "$DIR_CLAUDE" = CLAUDE.md ] && agents_linked; then
          info "AGENTS.md is linked to CLAUDE.md (symbolic link or @AGENTS.md), a single source of rules"
        elif [ "$DIR_CLAUDE" = .claude/CLAUDE.md ] && grep -qE '^[[:space:]]*@\.\./AGENTS\.md[[:space:]]*$' .claude/CLAUDE.md 2>/dev/null; then
          info "AGENTS.md is linked to CLAUDE.md (.claude/CLAUDE.md imports it), a single source of rules"
        elif [ -n "$DIR_CLAUDE" ]; then
          warn "AGENTS.md and CLAUDE.md coexist. While a CLAUDE.md exists, Claude Code does not read AGENTS.md: it reads it only when no CLAUDE.md, .claude/CLAUDE.md or CLAUDE.local.md exists (since 2.1.277). Codex does not read CLAUDE.md. Without a link, two sources diverge in silence. The link is an @AGENTS.md line at the top of CLAUDE.md, or a symbolic link"
        else
          info "AGENTS.md present, it carries the rules here. The convention grafts onto it instead of creating a CLAUDE.md"
          # A CLAUDE.local.md counts as project instructions: its presence takes AGENTS.md out
          # of what Claude Code loads, and it is usually not committed.
          if [ -f CLAUDE.local.md ]; then
            info "CLAUDE.local.md hides AGENTS.md from Claude Code: AGENTS.md is read only when no CLAUDE.md, .claude/CLAUDE.md or CLAUDE.local.md exists"
          fi
        fi ;;
      memory-bank|.roo)
        warn "$c present, it is a competing agent memory convention. It carries the same knowledge as the pillars, and two copies diverge. Choose which one holds and archive the other" ;;
      *)
        info "$c present, another agent convention. Check that it does not repeat the pillars" ;;
    esac
  done
fi

# A block opened and never closed: every key read after it is doubtful, the reader takes the
# rest of the file for the block.
if conv_block_unclosed; then
  block "the contexte:convention block is never closed (no --> after it). Its keys cannot be trusted: close it" "$(conv_find)"
fi

# Block version. A block without a `version:` line or in an old version comes from an older
# skill: the UPGRADE mode of the skill fixes it. With no block at all, section 1 says so and
# ctx-init.sh adds it, there is nothing to upgrade.
case "$BLOCK_V" in
  0) ;;
  ''|*[!0-9]*)
    warn "the contexte:convention block carries an unreadable version ($BLOCK_V). Run the UPGRADE mode of the skill" "$(conv_find)" ;;
  *)
    if [ "$BLOCK_V" -lt "$CTX_VERSION" ]; then
      if [ -z "$(conv_read version)" ]; then
        warn "the contexte:convention block has no version: line, it comes from an old version of the skill (the current one is $CTX_VERSION). Run the UPGRADE mode of the skill" "$(conv_find)"
      else
        warn "the contexte:convention block is at version $BLOCK_V, the current one is $CTX_VERSION. Run the UPGRADE mode of the skill" "$(conv_find)"
      fi
    fi ;;
esac

if [ "$KIT_COMPLETE" -eq 1 ] && [ -z "$COMPETING" ]; then
  ok "a single convention carrier, nothing competes with the pillars"
elif [ "$KIT_COMPLETE" -eq 0 ]; then
  info "the kit is incomplete, see section 1. The SETUP mode grafts onto what exists"
fi


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
