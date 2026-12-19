#!/usr/bin/env bash
#
# audit/s11-hygiene.sh: section 11, structure and hygiene.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 11. structure and hygiene ------------------------------------------------
# What section 10 does not measure in lines: finished plans, drifting summaries, automatic
# memory, submodules, pitfalls, agents.
echo
echo "11. Structure and hygiene"
SEC=11

# Executed plans. The rule for a "finished" plan is that of ctx-rotation.sh --plans, it is
# called as a dry run instead of copied. A finished plan that keeps open boxes or goes
# over 300 lines has not been compressed.
if [ -n "$PLANS_DIR" ] && [ -d "$PLANS_DIR" ] && [ -f "$SCRIPTS_DIR/ctx-rotation.sh" ]; then
  if [ -n "$ROT_OUT" ]; then
    wait "$ROT_PID" 2>/dev/null || true
    ROT_PID=""
    plans_output="$(cat "$ROT_OUT")"
  else
    plans_output="$(bash "$SCRIPTS_DIR/ctx-rotation.sh" --plans --dry-run --root "$ROOT" 2>/dev/null || true)"
  fi
  nbp=0; bad_plans=0
  while IFS= read -r l; do
    case "$l" in "  - "*) ;; *) continue ;; esac
    p="${l#  - }"; p="${p%% *}"
    [ -f "$p" ] || continue
    nbp=$((nbp + 1))
    n="$(count_lines "$p")"
    o="$(grep -c '\[ \]' "$p" || true)"
    if [ "${o:-0}" -gt 0 ] || [ "$n" -gt 300 ]; then
      bad_plans=$((bad_plans + 1))
      warn "$p: executed plan that stays heavy ($n lines, ${o:-0} open [ ] box(es), cap 300 lines). To compress then archive: ctx-rotation.sh --plans" "$p"
    fi
  done <<EOT
$plans_output
EOT
  if [ "$bad_plans" -eq 0 ]; then
    ok "no executed plan to compress"
  fi
fi

# Recomputable summaries. The "Recently archived" section of docs/README.md summarizes the
# archive index, which is the source. A line of the summary absent from the source is false.
if [ -n "$DOCS_DIR" ] && [ -f "$DOCS_DIR/README.md" ] && [ -n "$ARCH_DIR" ] && [ -f "$ARCH_DIR/README.md" ]; then
  SUMMARY="$(awk '/^#+ / { inside = ($0 ~ /[Aa]rchiv/); next } inside' "$DOCS_DIR/README.md")"
  nres=0; wrong=0
  while IFS= read -r l; do
    d="$(grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' <<<"$l" | sed -n '1p' || true)"
    [ -n "$d" ] || continue
    toks="$(printf '%s' "$l" | grep -oE '`[^`]+`' | tr -d '`' || true)"
    [ -n "$toks" ] || continue
    nres=$((nres + 1))
    found=0
    while IFS= read -r t; do
      [ -n "$t" ] || continue
      if [ -n "$(grep -F -- "$d" "$ARCH_DIR/README.md" | grep -F -- "$t" || true)" ]; then found=1; fi
    done <<EOT
$toks
EOT
    if [ "$found" -eq 0 ]; then
      wrong=$((wrong + 1))
      warn "$DOCS_DIR/README.md: the archived line of $d ($(head -1 <<<"$toks")) is not found in $ARCH_DIR/README.md. The summary is recomputed from the archive index" "$DOCS_DIR/README.md"
    fi
  done <<EOT
$SUMMARY
EOT
  # The most recent archive that is not a log rotation must appear in the summary.
  latest="$(awk -F'|' '/^\|---/ { t = 1; next }
      t && NF >= 6 {
        d = $2; o = $3; r = $6
        gsub(/^[ \t]+|[ \t]+$/, "", d); gsub(/^[ \t]+|[ \t]+$/, "", o); gsub(/^[ \t]+|[ \t]+$/, "", r)
        if (d !~ /^[0-9][0-9][0-9][0-9]-/) next
        if (o == r) next
        print d "|" o; exit
      }' "$ARCH_DIR/README.md")"
  if [ -n "$latest" ] && [ "$nres" -gt 0 ]; then
    rd="${latest%%|*}"; ro="${latest#*|}"
    ro="$(grep -oE '`[^`]+`' <<<"$ro" | sed -n '1p' | tr -d '`' || true)"
    if [ -n "$ro" ] && ! grep -qF -- "$ro" <<<"$SUMMARY" && ! grep -qF -- "$(basename "$ro")" <<<"$SUMMARY"; then
      info "$DOCS_DIR/README.md: the « recently archived » summary lacks the latest archive, of $rd ($ro). Recompute it from $ARCH_DIR/README.md" "$DOCS_DIR/README.md"
    fi
  fi
  if [ "$nres" -gt 0 ] && [ "$wrong" -eq 0 ]; then
    ok "the archive summary of $DOCS_DIR/README.md is found in $ARCH_DIR/README.md"
  fi
fi

# Automatic project memory. Claude Code stores the index under
# ~/.claude/projects/<project path, every non-alphanumeric character as a dash>/memory/MEMORY.md
# and only loads its first 200 lines. If absent, there is nothing to say.
auto_memory_index() { # -> path of this project's MEMORY.md, nothing if it does not exist
  local base c r gc main="" real=""
  base="${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}/projects"
  # Claude Code files the memory per git repository, shared by its worktrees. From a linked
  # worktree the folder is the main checkout's, so it is looked up first, then the worktree's
  # own path.
  gc="$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null || true)"
  if [ -n "$gc" ]; then
    case "$gc" in /*) ;; *) gc="$ROOT/$gc" ;; esac
    if [ "$(basename "$gc")" = .git ]; then main="$(cd "$gc/.." 2>/dev/null && pwd -P || true)"; fi
  fi
  # The path as given, then its physical form: a temp folder behind a symlink (macOS) has two.
  real="$(cd "$ROOT" 2>/dev/null && pwd -P || true)"
  for r in "$main" "$ROOT" "$real"; do
    [ -n "$r" ] || continue
    for c in "$(printf '%s' "$r" | sed 's/[^A-Za-z0-9]/-/g')" "$(printf '%s' "$r" | sed 's|/|-|g')"; do
      if [ -f "$base/$c/memory/MEMORY.md" ]; then printf '%s\n' "$base/$c/memory/MEMORY.md"; return 0; fi
    done
  done
  return 0
}
# Text in ASCII lowercase, everything else as single spaces: two sentences that only differ
# by punctuation or case become identical.
norm_txt() {
  LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C sed 's/[^a-z0-9]/ /g' | LC_ALL=C tr -s ' '
}
MEM="$(auto_memory_index)"
if [ -n "$MEM" ]; then
  nm="$(count_lines "$MEM")"
  thresholds_of memoire-auto 150 200
  if [ "$nm" -gt "$THR_A" ]; then
    warn "automatic memory index: $nm lines, warning threshold $THR_A ($MEM). Claude Code only loads the first 200 lines, the rest is invisible. Merge or drain the entries whose content has an owner in the repo" "$MEM"
  else
    ok "automatic memory index: $nm lines"
  fi
  # Entries that copy CLAUDE.md: a project rule lives in CLAUDE.md, memory keeps what has no
  # other owner. Equality after normalization, 50 characters at least.
  if [ -f CLAUDE.md ]; then
    BLOB="$( { cat CLAUDE.md; if [ -n "$CLAUDE_REDIRECT" ] && [ -f "$CLAUDE_REDIRECT" ]; then cat "$CLAUDE_REDIRECT"; fi; } | norm_txt | tr '\n' ' ' | tr -s ' ')"
    memdir="$(dirname "$MEM")"
    nrec=0
    for ef in $(grep -oE '\]\([^)#:]+\.md\)' "$MEM" | sed 's/^](//; s/)$//' | sort -u || true); do
      [ -f "$memdir/$ef" ] || continue
      copy=""
      # A single awk per entry: it skips the header, normalizes each line like norm_txt
      # (ASCII lowercase, everything else as a space, tight spaces, edges removed) and only
      # returns segments of at least 50 characters. In C, like norm_txt: a byte stays a
      # byte, and any byte outside a-z0-9 falls into the space.
      while IFS= read -r seg; do
        case "$BLOB" in *"$seg"*) copy="$seg"; break ;; esac
      done <<EOT
$(LC_ALL=C awk 'NR == 1 && /^---/ { fm = 1; next } fm && /^---/ { fm = 0; next }
     !fm { if (++n > 200) next
           s = tolower($0); gsub(/[^a-z0-9]/, " ", s); gsub(/  +/, " ", s)
           sub(/^ /, "", s); sub(/ $/, "", s)
           if (length(s) >= 50) print s }' "$memdir/$ef")
EOT
      if [ -n "$copy" ]; then
        nrec=$((nrec + 1))
        warn "automatic memory: the entry $ef copies CLAUDE.md (« $(printf '%s' "$copy" | cut -c1-60) »). A project rule lives in CLAUDE.md, not duplicated in memory" "$MEM"
      fi
    done
    if [ "$nrec" -eq 0 ]; then ok "no automatic memory entry copies CLAUDE.md"; fi
  fi
fi

# Parent and submodules. A child that has its own kit is not described as kit-less by the
# parent's map, and the parent's pointer does not lag behind the child's state.
# Does the path of a submodule appear in the line as a word? A submodule `ops` or `lib`
# must not be found in "workshops" or "lib.rs" nor in "docs/ops". Before: start of line, or a
# character that is neither a letter, a digit, nor _ . / -. After: end of line, or a
# character that is neither a letter, a digit, nor _ -, a final dot remaining allowed.
# Backticks, spaces, punctuation and the / of a folder therefore bound the path.
word_in_line() { # <path> <line>: code 0 if the path appears there as a word
  local p="$1" rest="$2" pre="" before after cb ca c2
  while :; do
    case "$rest" in *"$p"*) ;; *) return 1 ;; esac
    before="${rest%%"$p"*}"; after="${rest#*"$p"}"
    pre="$pre$before"
    cb="${pre: -1}"; ca="${after:0:1}"; c2="${after:1:1}"
    case "$cb" in
      ''|[![:alnum:]_./-])
        case "$ca" in
          ''|[![:alnum:]_.-]) return 0 ;;
          .) case "$c2" in ''|[![:alnum:]_]) return 0 ;; esac ;;
        esac ;;
    esac
    pre="$pre$p"; rest="$after"
  done
}

RE_NO_KIT="(sans|pas de|aucun|aucune|n'a pas|ne porte pas|ne possede pas|ni )[^|.]{0,40}(kit|pilier|pillar|CODEMAP|TODOS|CHANGELOG)|no (own )?kit|without (its|a) own|(has|have) no [^|.]{0,40}(kit|pillar)|(lacks|missing) [^|.]{0,40}(kit|pillar)"
while IFS= read -r p; do
  [ -n "$p" ] || continue
  [ -e "$p/.git" ] || continue
  if [ -f "$p/CODEMAP.md" ] && [ -f "$p/TODOS.md" ] && [ -f "$p/CHANGELOG.md" ]; then
    against=""
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      txt="${l#*:}"; txt="${txt#*:}"
      word_in_line "$p" "$txt" || continue
      if grep -qiE "$RE_NO_KIT" <<<"$txt"; then against="$l"; break; fi
    done <<EOT2
$(grep -nF -- "$p" CODEMAP.md CLAUDE.md 2>/dev/null || true)
EOT2
    if [ -n "$against" ]; then
      warn "$p carries its own kit (CODEMAP, TODOS, CHANGELOG), but ${against%%:*} line $(printf '%s' "$against" | cut -d: -f2) says otherwise. Fix the parent's map" "${against%%:*}"
    fi
  fi
  sha="$(git ls-tree HEAD -- "$p" 2>/dev/null | awk '$2 == "commit" && !seen { print $3; seen = 1 }')"
  if [ -n "$sha" ] && git -C "$p" cat-file -e "$sha^{commit}" 2>/dev/null; then
    dptr="$(git -C "$p" show -s --format=%ci "$sha" 2>/dev/null | cut -c1-10)"
    dstat="$(git -C "$p" log -1 --format=%ci -- TODOS.md 2>/dev/null | cut -c1-10)"
    if [ -n "$dptr" ] && [ -n "$dstat" ] && [[ "$dstat" > "$dptr" ]]; then
      info "$p: the parent's pointer is dated $dptr, the child's last state change (TODOS.md) $dstat. Advance the pointer: git add $p" "$p"
    fi
  fi
done <<EOT
$SUBMODULES
EOT

# Marked pitfalls. A pitfall has an owner: the module page, its zone map, the root map when
# there is no zone, or docs/pitfalls/ for those without a module. A pitfall left in TODOS.md
# will be lost with the resume block. docs/pieges/ (French name) is read like docs/pitfalls/.
P_PAGE=0; P_ZONE=0; P_ROOT=0; P_PITFALLS=0; P_CLAUDE=0; P_TODOS=0; P_OTHER=0; P_OTHERS=""
MARKED="$(find . "${PRUNE[@]}" -o -name '*.md' -exec grep -cHF '🪤' {} + 2>/dev/null | grep -v ':0$' || true)"
while IFS= read -r l; do
  [ -n "$l" ] || continue
  f="${l%:*}"; f="${f#./}"; c="${l##*:}"
  case "$f" in
    CHANGELOG.md) ;;
    "$PLANS_DIR"/*) ;;
    TODOS.md) P_TODOS=$((P_TODOS + c)) ;;
    CLAUDE.md) P_CLAUDE=$((P_CLAUDE + c)) ;;
    CODEMAP.md) P_ROOT=$((P_ROOT + c)) ;;
    */CODEMAP.md) P_ZONE=$((P_ZONE + c)) ;;
    "$DOCS_DIR"/pitfalls/*|"$DOCS_DIR"/pieges/*) P_PITFALLS=$((P_PITFALLS + c)) ;;
    "$DOCS_DIR"/modules/*|"$DOCS_DIR"/features/*) P_PAGE=$((P_PAGE + c)) ;;
    *) P_OTHER=$((P_OTHER + c)); P_OTHERS="${P_OTHERS:+$P_OTHERS, }$f" ;;
  esac
done <<EOT
$MARKED
EOT
P_TOTAL=$((P_PAGE + P_ZONE + P_ROOT + P_PITFALLS + P_CLAUDE + P_TODOS + P_OTHER))
if [ "$P_TOTAL" -gt 0 ]; then
  info "$P_TOTAL pitfall(s) marked 🪤: $P_PAGE in a module page, $P_ZONE in a zone map, $P_ROOT in the root map, $P_PITFALLS in $DOCS_DIR/pitfalls/, $P_CLAUDE in CLAUDE.md, $P_TODOS in TODOS.md, $P_OTHER elsewhere"
  if [ "$P_TODOS" -gt 0 ]; then
    warn "TODOS.md carries $P_TODOS pitfall(s) 🪤 without an owner. A pitfall goes in the module page, its zone map, or $DOCS_DIR/pitfalls/ if it has no module" TODOS.md
  fi
  if [ "$P_OTHER" -gt 0 ]; then
    info "pitfall(s) 🪤 outside a recognized owner: $P_OTHERS"
  fi
fi
if [ -n "$DOCS_DIR" ] && [ -d "$DOCS_DIR/pitfalls" ]; then
  info "$DOCS_DIR/pitfalls/: owner of the pitfalls that have no module ($P_PITFALLS marked pitfall(s))"
fi
if [ -n "$DOCS_DIR" ] && [ -d "$DOCS_DIR/pieges" ]; then
  info "$DOCS_DIR/pieges/: owner of the pitfalls that have no module ($P_PITFALLS marked pitfall(s))"
fi

# Project agents. A `model:` with a frozen identifier does not follow the latest version of
# its family, an agent without `model:` inherits the main session's model, often Opus.
if [ -d .claude/agents ]; then
  nag=0; bad=0
  for a in $(find .claude/agents -maxdepth 1 -type f -name '*.md' 2>/dev/null | LC_ALL=C sort); do
    if [ -n "$EXCEPTIONS" ] && exception_of agent "$a"; then continue; fi
    nag=$((nag + 1))
    m="$(fm_value "$a" model)"
    if [ -z "$m" ]; then
      bad=$((bad + 1))
      warn "$a: no model:, the agent inherits the main session's model, often Opus. Set an alias: haiku, sonnet or opus" "$a"
    elif model_pinned "$m"; then
      bad=$((bad + 1))
      case "$m" in
        *[Hh]aiku*) al=haiku ;;
        *[Ss]onnet*) al=sonnet ;;
        *[Oo]pus*) al=opus ;;
        *) al="haiku, sonnet or opus" ;;
      esac
      warn "$a: model: $m is a frozen identifier, it does not follow the latest version of its family. Set the alias: $al" "$a"
    fi
  done
  if [ "$nag" -gt 0 ] && [ "$bad" -eq 0 ]; then ok "$nag project agent(s) with a model: alias"; fi
fi

# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
