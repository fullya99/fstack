#!/usr/bin/env bash
#
# audit/s01-kit.sh: section 1, presence of the kit.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 1. kit presence ----------------------------------------------------------
echo
echo "1. Context kit"
SEC=1
for f in CODEMAP.md TODOS.md CHANGELOG.md; do
  if [ -f "$f" ]; then ok "$f"; else warn "$f missing"; fi
done
if [ ! -f CLAUDE.md ] && [ -f .claude/CLAUDE.md ]; then
  # Claude Code loads ./CLAUDE.md or ./.claude/CLAUDE.md: the second is a valid support of the
  # project rules, read like the first.
  if ! grep -q '[^[:space:]]' .claude/CLAUDE.md 2>/dev/null; then
    warn ".claude/CLAUDE.md is empty. The project rules have no support" .claude/CLAUDE.md
  else
    ok ".claude/CLAUDE.md"
  fi
elif [ ! -f CLAUDE.md ]; then
  info "CLAUDE.md absent, the project rules have no support"
elif [ -n "$CLAUDE_REDIRECT" ]; then
  info "CLAUDE.md is only a redirect to $CLAUDE_REDIRECT, that file carries the rules"
  # A redirect that leads nowhere, or to an empty file: no rule is loaded.
  if [ ! -f "$CLAUDE_REDIRECT" ]; then
    warn "CLAUDE.md redirects to $CLAUDE_REDIRECT, which does not exist. No project rule is loaded" CLAUDE.md
  elif ! grep -q '[^[:space:]]' "$CLAUDE_REDIRECT" 2>/dev/null; then
    warn "CLAUDE.md redirects to $CLAUDE_REDIRECT, which is empty. No project rule is loaded" CLAUDE.md
  fi
elif ! grep -q '[^[:space:]]' CLAUDE.md 2>/dev/null; then
  warn "CLAUDE.md is empty. The project rules have no support, or an @AGENTS.md redirect if another file carries them" CLAUDE.md
else
  ok "CLAUDE.md"
fi
# Leftover of a four-pillar convention. The content has an owner elsewhere now, leaving it
# in place creates two sources of truth.
# A project that uses it on purpose declares it in ecarts: (MEMORY.md=<justification>):
# the warning becomes an info that quotes the justification.
if [ -f MEMORY.md ]; then
  MEMORY_GAP=""
  case "$(conv_read ecarts)" in
    *MEMORY.md=*)
      MEMORY_GAP="$(conv_read ecarts | sed -e 's/^.*MEMORY\.md=//' -e 's/,[[:space:]]*[A-Za-z][A-Za-z0-9._-]*=.*$//' -e 's/[[:space:]]*$//')"
      ;;
  esac
  if [ -n "$MEMORY_GAP" ]; then
    info "MEMORY.md committed at the root, gap declared in ecarts: $MEMORY_GAP"
  else
    warn "MEMORY.md present, the convention no longer has a memory pillar. Declare the gap in the ecarts: line of the block (MEMORY.md=<justification>), or drain the file: decisions to docs/decisions/, pitfalls to the module page or the sensitive zones of the CODEMAP, preferences to CLAUDE.md"
  fi
fi
if [ -z "$DOCS_DIR" ]; then
  info "the block declares docs: aucune, no pages in this project"
elif [ -d "$DOCS_DIR" ]; then
  ok "$DOCS_DIR/"
  [ -f "$DOCS_DIR/README.md" ] || warn "$DOCS_DIR/README.md missing, the index is required"
else
  warn "$DOCS_DIR/ missing"
fi
if [ -z "$ARCH_DIR" ]; then
  info "the block declares archives: aucune, nothing is archived in this project"
elif [ -d "$ARCH_DIR" ]; then
  ok "$ARCH_DIR/"
  [ -f "$ARCH_DIR/README.md" ] || warn "$ARCH_DIR/README.md missing, the index is required"
else
  warn "$ARCH_DIR/ missing"
fi

BLOCK_FILE="$(conv_find)"
if [ -n "$PROFILE" ]; then
  info "declared profile: $PROFILE"
elif [ -n "$BLOCK_FILE" ]; then
  info "contexte:convention block read in $BLOCK_FILE, no declared profile"
else
  info "no contexte:convention block, default paths"
fi

# Without --root, the root is inferred from git, so calling the script from a subproject
# audits the PARENT and not the subproject. Silent and costly.
if [ "$ROOT_INFERRED" -eq 1 ] && [ "$CALL_DIR" != "$ROOT" ]; then
  warn "called from ${CALL_DIR#"$ROOT"/}, but $ROOT is what gets audited. The root is inferred from git. To audit the subproject: ctx-audit.sh --root ${CALL_DIR#"$ROOT"/}"
fi

# Context outside git. A .md ignored by git (local notes, context-input/, CLAUDE.local.md)
# is still context, the audit reads it like the rest. But it travels neither to a colleague
# nor to another machine: an info, never a warning. What lives under a pruned folder
# (node_modules, an engine Library/, `ignorer:`) does not count. A single awk filters the
# git list against the pruning patterns, without a subprocess per path.
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  GIT_IGNORED="$(git -c core.quotepath=off ls-files -o -i --exclude-standard -- '*.md' 2>/dev/null | LC_ALL=C awk -v ex="$EXCLUDED" '
    BEGIN {
      n = split(ex, words, " ")
      for (i = 1; i <= n; i++) {
        if (words[i] == "-not" || words[i] == "-path") continue
        p = words[i]
        gsub(/[][\\.+?(){}|^$]/, "\\\\&", p)
        gsub(/\*/, ".*", p)
        patterns[++k] = "^" p "$"
      }
    }
    {
      q = "./" $0; skip = 0
      for (i = 1; i <= k; i++) if (q ~ patterns[i]) { skip = 1; break }
      if (skip) next
      nb++
      if (nb <= 3) ex3 = ex3 (nb > 1 ? ", " : "") $0
    }
    END { if (nb > 0) printf "%d\t%s\n", nb, ex3 }' || true)"
  if [ -n "$GIT_IGNORED" ]; then
    info "${GIT_IGNORED%%"$TAB"*} context .md file(s) ignored by git: they travel neither to a colleague nor to another machine (examples: ${GIT_IGNORED#*"$TAB"})"
  fi
fi


# A pillar left as the template is a kit that describes nothing: every other check passes on
# it, and the summary would say the docs and the repo agree. Placeholders are the `<...>`
# of the templates, counted outside code blocks, comments and inline code.
for p in CODEMAP.md TODOS.md; do
  [ -f "$p" ] || continue
  ph="$(md_no_code "$p" | sed 's/`[^`]*`//g' | grep -cE '<[a-z][^<>]*>' || true)"
  if [ "${ph:-0}" -ge 3 ]; then
    warn "$p still carries $ph template placeholder(s) (<...>): it describes nothing yet. Fill it from the repo, or delete the sections that do not apply" "$p"
  fi
done

# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
