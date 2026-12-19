#!/usr/bin/env bash
#
# audit/s10-budget.sh: section 10, context budget, resume cost and ratchet.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 10. context budget -------------------------------------------------------
# Docs that are true but too long to be read are lost docs. Each surface has a target, a
# warning threshold and a blocker threshold. The numbers are those of references/BUDGET.md,
# they change there and here at the same time.
echo
echo "10. Context budget"
SEC=10

# A top-level folder with no text file in it (virtual disks, ISOs, downloaded binaries) is
# context for nobody: it counts neither in the size nor as a zone. The test stays cheap on a
# folder of several GB: a known extension decides alone, otherwise the first 512 bytes are
# read for a NUL byte, never a whole file, and at most 200 files are examined per folder.
BIN_DIRS=" "
BIN_INFO=""
# The rule lives in binary_dirs (ctx-common.sh), shared with ctx-init.sh: both count the same.
while IFS="$TAB" read -r _n _all; do
  [ -n "$_n" ] || continue
  BIN_DIRS="$BIN_DIRS./$_n "
  BIN_N=$(( ${BIN_N:-0} + _all ))
  BIN_INFO="$BIN_INFO$_n ($_all files), "
  _kb="$(du -sk "$_n" 2>/dev/null | awk '{ print $1 + 0 }')"
  _kb="${_kb:-0}"
  if   [ "$_kb" -ge 1048576 ]; then _vol="$((_kb / 1048576)).$((_kb % 1048576 * 10 / 1048576)) GB"
  elif [ "$_kb" -ge 1024 ];    then _vol="$((_kb / 1024)).$((_kb % 1024 * 10 / 1024)) MB"
  else _vol="$_kb KB"; fi
  _git=""
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1 \
     && [ -z "$(git ls-files -- "$_n" 2>/dev/null | head -n 1)" ]; then
    _git=", not tracked by git"
  fi
  info "$_n/: $_all files, $_vol$_git, none of the ones examined is text. It counts neither in the size nor as a zone. To skip it in every check, add to the contexte:convention block: ignorer: $_n/**"
done <<EOT
$(binary_dirs "${DOCS_DIR##*/}" "${ARCH_DIR:-}")
EOT

# project size, in files
NB_FILES="$(find_pruned . -type f | wc -l | tr -d ' ')"
NB_FILES=$(( NB_FILES - ${BIN_N:-0} ))
SIZE="$(size_name "$NB_FILES")"
info "measured size: $SIZE, $NB_FILES files outside dependencies"
# --budget is what the debrief runs and section 4 is not part of it: the pages with no
# `reviewed on` date are named here, the same way, so the debrief can hand them to the reviewer.
if [ "${BUDGET_ONLY:-0}" -eq 1 ] && [ -n "${DOCS_DIR:-}" ] && [ -d "$DOCS_DIR" ]; then
  _nr=0; _nrl=""
  while IFS="$US" read -r _f _h _vd _sc; do
    [ -n "$_f" ] && [ -n "$_h" ] || continue
    if [ -n "$EXCEPTIONS" ] && exception_of fiche "$_f"; then continue; fi
    page_is_adr "$_f" && continue
    case "$_h" in *[Rr]eviewed\ on*|*[Rr]elue\ le*|*[Rr]elu\ le*) continue ;; esac
    _nr=$((_nr + 1)); _nrl="$_nrl$_f$NL"
  done <<EOT
$(find "$DOCS_DIR" -name '*.md' -not -name 'README.md' 2>/dev/null | sort | page_headers)
EOT
  [ "$_nr" -eq 0 ] || info "$(unreviewed_line "$_nr" "$_nrl")"
fi
# A pruning is always named. Beyond the fixed list (node_modules, dist, target...), three
# sources can skip files: a game engine recognized by its marker at the root, a folder that
# carries a CACHEDIR.TAG, the block's `ignorer:` key.
# An engine is recognized by its marker, at the root or down to depth 3: each root found
# has its line, with its folder.
PR_CACHE=""; PR_IGN=""; PR_CAP=""
while IFS= read -r _l; do
  [ -n "$_l" ] || continue
  _c="${_l%%"$TAB"*}"; _d="${_l#*"$TAB"}"; _r="${_d%%"$TAB"*}"; _d="${_d#*"$TAB"}"
  case "$_c" in
    Unity|Unreal|Godot|'Unreal plugin')
      _m=""
      if [ "$_r" = . ]; then
        case "$_c" in
          Unity)  _m="Unity pruning, recognized by ProjectSettings/ProjectVersion.txt at the root" ;;
          Unreal) _m="Unreal pruning, recognized by a .uproject file at the root" ;;
          Godot)  _m="Godot pruning, recognized by project.godot at the root" ;;
        esac
      else
        case "$_c" in
          Unity)           _m="Unity pruning ($_r/), recognized by $_r/ProjectSettings/ProjectVersion.txt" ;;
          Unreal)          _m="Unreal pruning ($_r/), recognized by a .uproject file in $_r/" ;;
          'Unreal plugin') _m="Unreal plugin pruning ($_r/), recognized by its .uplugin file" ;;
          Godot)           _m="Godot pruning ($_r/), recognized by $_r/project.godot" ;;
        esac
      fi
      info "$_m: ${_d//, //, }/ count neither in the size nor in the checks" ;;
    CACHEDIR.TAG) PR_CACHE="${_d//, //, }/" ;;
    ignorer)      _n="$(exclusions_count_ignored "$_d")"
                  PR_IGN="${PR_IGN:+$PR_IGN, }$_d ($_n)"
                  PR_IGN_N=$(( ${PR_IGN_N:-0} + _n )) ;;
    cap)          PR_CAP="$_d" ;;
  esac
done <<EOT
$(exclusions_names_grouped)
EOT
[ -z "$PR_CACHE" ] || info "CACHEDIR.TAG pruning, signature verified: $PR_CACHE count neither in the size nor in the checks"
[ -z "$PR_IGN" ]   || info "the block's ignorer: key skips ${PR_IGN_N:-0} file(s): $PR_IGN"
[ -z "$PR_CAP" ]   || info "$PR_CAP game engine root(s) beyond the cap of 20: their generated folders are not pruned"
# The measure holds. `taille-forcee:` imposes it by hand and the checks then follow the
# forced value. A `taille:` line is no longer read since version 5.
FORCED_SIZE="$(conv_read taille-forcee)"
case "$FORCED_SIZE" in
  '') ;;
  petite|moyenne|grande)
    # A project that accepts the gap declares it in ecarts: (taille-forcee=<justification>),
    # the message is then said once, by the declaration, and not on every pass.
    case "$(conv_read ecarts)" in *taille-forcee*) _size_gap=1 ;; *) _size_gap="" ;; esac
    if [ "$FORCED_SIZE" != "$SIZE" ] && [ -z "$_size_gap" ]; then
      info "the block forces « taille-forcee: $FORCED_SIZE », the measure gives $SIZE ($NB_FILES files). The checks follow the forced value. Remove it if the measure fits" "$(conv_find)"
    fi
    SIZE="$FORCED_SIZE" ;;
  *) info "taille-forcee: $FORCED_SIZE is not a known size (petite, moyenne, grande), the measure is kept" ;;
esac
case "$BLOCK_V" in ''|*[!0-9]*) ;; *)
  if [ "$BLOCK_V" -ge 5 ] && [ -n "$DECLARED_SIZE" ]; then
    info "the taille: line is no longer read since version 5, the size is measured ($SIZE). Remove it, or turn it into taille-forcee:" "$(conv_find)"
  fi ;;
esac

# Root CLAUDE.md: neither state nor story. A file that carries many dates has absorbed
# history, and history has another owner.
# A CLAUDE.md reduced to a redirect carries nothing itself: we measure the file that
# carries the rules, and we do not say "ok" on a one-line file.
CLAUDE_READ=""
# An empty CLAUDE.md is reported in section 1, measuring it "ok" would contradict that.
if [ -f CLAUDE.md ] && grep -q '[^[:space:]]' CLAUDE.md 2>/dev/null; then
  if [ -z "$CLAUDE_REDIRECT" ]; then
    measure CLAUDE.md "CLAUDE.md" 150 200 40000
    CLAUDE_READ=CLAUDE.md
  elif [ -f "$CLAUDE_REDIRECT" ] && grep -q '[^[:space:]]' "$CLAUDE_REDIRECT" 2>/dev/null; then
    measure "$CLAUDE_REDIRECT" "$CLAUDE_REDIRECT (carries the rules of CLAUDE.md)" 150 200 40000 CLAUDE.md
    CLAUDE_READ="$CLAUDE_REDIRECT"
  fi
elif [ ! -f CLAUDE.md ] && [ -f .claude/CLAUDE.md ] && grep -q '[^[:space:]]' .claude/CLAUDE.md 2>/dev/null; then
  # .claude/CLAUDE.md carries the project rules when there is no root CLAUDE.md. It is
  # measured like it, under the same thresholds and the same `seuils:` and `ajourne:` key.
  measure .claude/CLAUDE.md ".claude/CLAUDE.md" 150 200 40000 CLAUDE.md
  CLAUDE_READ=.claude/CLAUDE.md
fi

# Emphasis and effort phrases in the root instruction files. Information only, never a
# warning: it names what a hook or a deny rule would apply and a sentence would only ask for.
# Code blocks, comments and code spans are not read, the words are counted whole.
emphasis_info() { # <file>
  local f="$1" ne nf parts
  [ -f "$f" ] || return 0
  ne="$(md_no_code "$f" | LC_ALL=C tr -c 'A-Za-z0-9_' '\n' | grep -cxE 'IMPORTANT|MUST|NEVER|ALWAYS' || true)"
  nf="$(md_no_code "$f" | LC_ALL=C tr 'A-Z' 'a-z' | grep -oE '(^|[^a-z])(think hard|be thorough|ultrathink)' | wc -l | tr -d ' ' || true)"
  parts=""
  [ "${ne:-0}" -gt 0 ] && parts="$ne emphasis word(s) in capitals"
  if [ "${nf:-0}" -gt 0 ]; then parts="${parts:+$parts and }$nf effort phrase(s)"; fi
  [ -n "$parts" ] || return 0
  info "$f: $parts. Capitals and effort phrases do not make a rule applied: a rule that must hold without exception wants a hook or a deny rule (references/HARD-RULES.md), the others go back to a plain sentence with their reason" "$f"
  return 0
}
for _f in CLAUDE.md .claude/CLAUDE.md AGENTS.md; do
  [ -f "$_f" ] || continue
  # A file linked to another one is read once, under the first name.
  case "$_f" in
    .claude/CLAUDE.md) [ -f CLAUDE.md ] && [ CLAUDE.md -ef "$_f" ] && continue ;;
    AGENTS.md)
      if [ -f CLAUDE.md ] && [ CLAUDE.md -ef AGENTS.md ]; then continue; fi
      if [ -f .claude/CLAUDE.md ] && [ .claude/CLAUDE.md -ef AGENTS.md ]; then continue; fi ;;
  esac
  emphasis_info "$_f"
done

if [ -n "$CLAUDE_READ" ]; then
  nd="$(grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' "$CLAUDE_READ" | wc -l | tr -d ' ')"
  [ "$nd" -gt 8 ] && warn "CLAUDE.md carries $nd dates, a state or a story has slipped in. State goes in TODOS, history in the CHANGELOG"
  grep -qiE '^\*\*(etat|état|state|status)|^#+ (.*[^[:alpha:]])?(etat|état|state|status)([^[:alpha:]]|$)' "$CLAUDE_READ" \
    && warn "CLAUDE.md carries a state paragraph. It belongs in the resume block of TODOS.md"
  # Careful heuristic, as an info: a line that carries a date AND a state or story verb. A
  # rules file says what is always true, not what happened.
  MONTHS_FR='janvier|fevrier|février|mars|avril|mai|juin|juillet|aout|août|septembre|octobre|novembre|decembre|décembre'
  MONTHS_EN='january|february|march|april|may|june|july|august|september|october|november|december'
  RE_FREE_DATE="[0-9]{4}-[0-9]{2}-[0-9]{2}|[0-9]{1,2}(er|st|nd|rd|th)? ($MONTHS_FR|$MONTHS_EN) [0-9]{4}|($MONTHS_EN) [0-9]{1,2}(st|nd|rd|th)?,? [0-9]{4}"
  RE_STORY='(etat|état|statut|status|state)[^.]{0,30}( au | le | du | depuis |as of| on | since )|en cours|derni(e|è)re (session|cl(o|ô)ture|mise)|livr(e|é)|termin(e|é)|session du|nous avons|on a |j.ai |a (e|é)t(e|é)|reste (a|à) |prochaine (session|etape|étape)|in progress|last (session|debrief|update)|delivered|finished|completed|session of|we (have|did)|(^|[^[:alpha:]])i (did|have)|has been|remains to|next (session|step)'
  story="$(md_no_code "$CLAUDE_READ" | grep -iE "$RE_FREE_DATE" | grep -iE "$RE_STORY" || true)"
  ns_story="$(printf '%s' "$story" | grep -c . || true)"
  if [ "${ns_story:-0}" -ge 2 ]; then
    info "CLAUDE.md: $ns_story line(s) carry a date and a state or story verb, for example « $(head -1 <<<"$story" | cut -c1-70) ». State goes in the resume block of TODOS, the story in the CHANGELOG" CLAUDE.md
  fi
fi

# Unbounded startup instruction: a CLAUDE.md or AGENTS.md that orders reading in full a
# file longer than its blocker threshold. "read TODOS.md" loads the whole file, "read the
# resume block of TODOS.md" loads only a part.
RE_ORDER='(^|[^[:alpha:]])(lis|lire|lisez|read|ouvre|ouvrir|ouvrez|consulte|consulter)([^[:alpha:]]|$)'
RE_NEG="(^|[^[:alpha:]])(ne|n')[^.]{0,25}(pas|jamais|plus)|jamais|sans lire|do not|don't|never|inutile|pas besoin"
# A bounded read limits the scope: "the resume block of X", "section Y of X", "the first 40
# lines", "head -n", "only the resume block", "up to ...". A bare word bounds nothing:
# "first", "for the last session" do not say which part to read, and the file loads in full.
# The `X.md#title` anchor also bounds, it is tested apart in unbounded_orders.
# The start of a word is written (^|[^[:alpha:]]): "partir de" does not contain "partie".
AV='(^|[^[:alpha:]])'
RE_BOUND="${AV}(bloc|block|section|rubrique|chapitre|paragraphe|partie|heading|titre)[^.]{0,40}( de | du | d'| of | in | dans | from )"
RE_BOUND="$RE_BOUND|${AV}(uniquement|seulement|only)[^.]{0,30}${AV}(bloc|block|section|rubrique|partie|part|lignes|lines|header|heading|resume|reprise)"
RE_BOUND="$RE_BOUND|[0-9]+[[:space:]]+(premi|derni|first|last)|${AV}(premi[eè]res?|derni[eè]res?|first|last|top)[[:space:]]+[0-9]+"
RE_BOUND="$RE_BOUND|${AV}(head|tail)[[:space:]]+-|${AV}sed[[:space:]]+-n|[0-9]+[[:space:]]+(lignes|entrees|entrées|lines|entries)"
RE_BOUND="$RE_BOUND|${AV}(haut|debut|début|top|beginning|start)[[:space:]]+(de|du|of)[[:space:]]+(la |le |l'|the )?[A-Za-z0-9_./-]*[.]md"
RE_BOUND="$RE_BOUND|jusqu|${AV}(until|up to)${AV}|§"
# The lines of a file outside code blocks, each preceded by its number and ":".
numbered_lines() { # <file>
  awk '/^[ \t]*```/ { f = !f; next } !f { print NR ":" $0 }' "$1"
  return 0
}
unbounded_orders() { # <file>
  local f="$1" l num txt tok n seen=""
  [ -f "$f" ] || return 0
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    num="${l%%:*}"; txt="${l#*:}"
    if grep -qiE "$RE_NEG" <<<"$txt"; then continue; fi
    if grep -qiE "$RE_BOUND" <<<"$txt"; then continue; fi
    for tok in $(printf '%s\n' "$txt" | grep -oE '[A-Za-z0-9_./-]+\.md' | sort -u || true); do
      tok="${tok#./}"
      case "$txt" in *"$tok#"*) continue ;; esac
      [ -f "$tok" ] || continue
      case " $seen " in *" $tok "*) continue ;; esac
      seen="$seen $tok"
      defaults_of "$tok"
      if [ "$DA" -eq 0 ]; then DA=250; DB=300; fi
      thresholds_of "$tok" "$DA" "$DB"
      n="$(count_lines "$tok")"
      if [ "$n" -gt "$THR_B" ]; then
        warn "$f: orders reading $tok without bounding the read (line $num), yet it is $n lines, blocker threshold $THR_B. Name the part to read, for example « the resume block of $tok »" "$f"
      fi
    done
  done <<EOT
$(numbered_lines "$f" | grep -iE "$RE_ORDER" || true)
EOT
  return 0
}
unbounded_orders CLAUDE.md
if [ ! -f CLAUDE.md ]; then unbounded_orders .claude/CLAUDE.md; fi
if [ -f AGENTS.md ] && ! [ CLAUDE.md -ef AGENTS.md ]; then unbounded_orders AGENTS.md; fi

# Root CODEMAP, and its heaviest section
if [ -f CODEMAP.md ]; then
  measure CODEMAP.md "CODEMAP.md" 300 400 40000 CODEMAP.md 30000
  sm="$(section_max CODEMAP.md)"
  [ -n "$sm" ] && [ "${sm%% *}" -gt 60 ] \
    && info "heaviest CODEMAP section: ${sm#* }, ${sm%% *} lines. Above 60, it calls for a zone or a page"
  # A `Tree` section is the old template's. Information only, nothing is asked: the
  # heading must be exactly `## Tree`, translated titles are not guessed.
  if md_no_code CODEMAP.md | grep -qE '^## +Tree[[:space:]]*$'; then
    info "CODEMAP.md has a Tree section. It describes the code, no script reads it, nothing has to be removed"
  fi
fi

# TODOS: the file, the resume block, and what has no business there
if [ -f TODOS.md ]; then
  measure TODOS.md "TODOS.md" 200 300 30000 TODOS.md 20000
  nb="$(resume_block_lines TODOS.md)"
  thresholds_of reprise 50 80
  if   [ "$nb" -gt "$THR_B" ]; then block "Resume state block: $nb lines, blocker threshold $THR_B. It is rewritten from the current state, it does not pile up"
  elif [ "$nb" -gt "$THR_A" ]; then warn "Resume state block: $nb lines, warning threshold $THR_A"
  elif [ "$nb" -gt 0 ];  then ok "Resume state block: $nb lines"; fi
  nc="$(grep -c '^- \[x\]' TODOS.md || true)"
  [ "${nc:-0}" -gt 0 ] && warn "TODOS.md keeps $nc checked task(s). A done task is deleted, the fact lives in the CHANGELOG"
  ns="$(grep -ciE '^## .*(session|séance|seance)' TODOS.md || true)"
  [ "${ns:-0}" -gt 0 ] && warn "TODOS.md carries $ns session report section(s). That is CHANGELOG material, TODOS keeps only the future"
fi

# CHANGELOG and any other log: number of entries, length, longest entry
journal() { # <file> <label>
  local f="$1" lib="$2" ne n em ja jb ea eb
  [ -f "$f" ] || return 0
  ne="$(count_dated_entries "$f")"; n="$(count_lines "$f")"
  # `seuils: <log>=N` sets the warning in lines, the number of entries follows in the same ratio.
  thresholds_of "$f" 1000 1500
  ja="$THR_A"; jb="$THR_B"
  ea=$(( 40 * ja / 1000 )); eb=$(( 60 * jb / 1500 ))
  deferred_of "$f"
  if [ -n "$DEF_N" ]; then
    : # a deferred log is judged by the ratchet, at the end of section 10
  elif [ "${ne:-0}" -ge "$eb" ] || [ "$n" -gt "$jb" ]; then
    block "$lib: $ne entries, $n lines. Blocker threshold $eb entries or $jb lines. Rotate: ctx-rotation.sh --file $f"
  elif [ "${ne:-0}" -ge "$ea" ] || [ "$n" -gt "$ja" ]; then
    warn "$lib: $ne entries, $n lines. Warning threshold $ea entries or $ja lines. Rotate: ctx-rotation.sh --file $f"
  else
    ok "$lib: $ne entries, $n lines"
  fi
  # The cap of 25 lines per entry applies AT WRITING TIME. A log is append-only, the past
  # is not rewritten, so an old entry that is too long is an info and not a warning. Only
  # the three most recent are still ours to fix.
  em="$(log_entries "$f" | sed -n '1,3p' | sort -rn | sed -n '1p')"
  if [ -n "$em" ] && [ "${em%% *}" -gt 40 ]; then
    warn "$lib: recent entry of ${em%% *} lines (${em#* }). An entry fits in 25 lines, the detail goes in a page"
  else
    ev="$(longest_entry "$f")"
    # if and not an [ ] && chain: the function must return 0, otherwise set -e kills the audit
    # on the healthiest case, a log without an old entry of more than 40 lines.
    if [ -n "$ev" ] && [ "${ev%% *}" -gt 40 ]; then
      info "$lib: the longest log entry is ${ev%% *} lines, but it is old. A log is not rewritten, the cap of 25 lines applies at writing time"
    fi
  fi
  return 0
}
journal CHANGELOG.md "CHANGELOG.md"

# Markdown sizes, measured in one go: one wc and one grep for all files instead of several
# subprocesses per file. One line per file, `lines<TAB>dated entries<TAB>path`. Fine
# measures (heading depth) then only run on the files that exceed a low threshold.
md_sizes() { # <list of paths, one per line, on standard input>
  local list wc_out gr_out
  list="$(cat)"
  [ -n "$list" ] || return 0
  # A variable does not keep null bytes: the list stays in lines, xargs -0 receives them
  # through a tr at each use. The ./ in front of each path prevents a name like `a=b.md`
  # from being read as an option, and `total` from being confused with the wc total line.
  wc_out="$(printf '%s\n' "$list" | sed 's|^|./|' | tr '\n' '\000' | xargs -0 wc -l 2>/dev/null || true)"
  gr_out="$(printf '%s\n' "$list" | sed 's|^|./|' | tr '\n' '\000' | xargs -0 grep -cHE "$RE_DATE_TITLE" 2>/dev/null || true)"
  { printf '%s\n' "$wc_out"; printf '@@GREP\n'; printf '%s\n' "$gr_out"; } | awk -v T="$TAB" '
    /^@@GREP$/ { gr = 1; next }
    !gr {
      sub(/^[ \t]+/, ""); i = index($0, " ")
      if (i == 0) next
      p = substr($0, i + 1)
      if (p == "total") next
      sub(/^\.\//, "", p); n[p] = substr($0, 1, i - 1); order[++k] = p
      next
    }
    {
      i = length($0)
      while (i > 0 && substr($0, i, 1) != ":") i--
      if (i == 0) next
      p = substr($0, 1, i - 1); sub(/^\.\//, "", p); e[p] = substr($0, i + 1)
    }
    END { for (j = 1; j <= k; j++) { p = order[j]; print n[p] T (p in e ? e[p] : 0) T p } }'
  return 0
}
MD_TABLE="$(docs_md | md_sizes)"
LOGS=""
# Files with ten dated entries or more: the filter is done in awk, a shell loop over
# several thousand lines costs more than it brings.
while IFS="$TAB" read -r n ne f; do
  [ -n "$f" ] || continue
  case "$f" in CHANGELOG.md|TODOS.md|CODEMAP.md|CLAUDE.md) continue ;; esac
  LOGS="$LOGS$NL$f"
  journal "$f" "log $f"
done <<EOT
$(printf '%s\n' "$MD_TABLE" | awk -F "$TAB" '$2 + 0 >= 10')
EOT

# docs/ pages that are too long. A log has already been measured as a log, its answer is
# rotation and not splitting.
if [ -n "$DOCS_DIR" ] && [ -d "$DOCS_DIR" ]; then
  while IFS="$TAB" read -r n ne f; do
    [ -n "$f" ] || continue
    case "$LOGS" in *"$NL$f"*) continue ;; esac
    deferred_of "$f"
    if [ -n "$DEF_N" ]; then continue; fi
    thresholds_of "$f" 250 300
    if   [ "$n" -gt "$THR_B" ]; then block "$f: $n lines, blocker threshold $THR_B. Split into two topics"
    elif [ "$n" -gt "$THR_A" ]; then warn "$f: $n lines, warning threshold $THR_A"; fi
  done <<EOT
$(find "$DOCS_DIR" -name '*.md' -not -name 'README.md' 2>/dev/null | sort | md_sizes)
EOT
fi

# Heading depth. A file with five levels or more carries several topics, it is the only
# numeric split rule a style guide publishes. Reported only beyond the target, otherwise
# it is noise: only files of more than 150 lines are read.
BIG="$(printf '%s\n' "$MD_TABLE" | awk -F "$TAB" '$1 + 0 > 150 { print $3 }')"
while IFS="$TAB" read -r d f; do
  [ -n "$f" ] || continue
  n="$(count_lines "$f")"
  info "$f: $d heading levels over $n lines. Beyond four, it is often several topics to split"
done <<EOT
$(printf '%s\n' "$BIG" | heading_depths)
EOT

# existing zones
for z in $ZONES; do
  measure "$z/CODEMAP.md" "zone map $z" 200 250 25000 "$z/CODEMAP.md" 20000
  [ -f "$z/CLAUDE.md" ] && measure "$z/CLAUDE.md" "zone CLAUDE.md $z" 40 60
done
for c in $(find_pruned . -name CLAUDE.md -path './*/*' -not -path './.claude/*' | sort); do
  d="${c%/CLAUDE.md}"; d="${d#./}"
  [ -f "$d/CODEMAP.md" ] || measure "$c" "zone CLAUDE.md $d" 40 60
done

# LINE length in the state files. A budget counted in lines does not see a table cell that
# swallowed a whole proof. Beyond the threshold (800 by default, `seuils: ligne=N`), one
# warning per file. ``` code blocks do not count.
thresholds_of ligne 800 0
LINE_LIMIT="$THR_A"
long_lines() { # <file>: "number line_number length" of the lines outside code blocks beyond the threshold
  # The length is counted in characters: with mawk, length counts bytes, and a line of 508
  # accented characters passed for a line of more than 800. In C, tr removes the UTF-8
  # continuation bytes (0x80 to 0xBF), only one byte per character remains. The filter is
  # done before awk and not in awk: an awk that reads UTF-8 itself would read the range as
  # code points. Newlines stay, the numbering is intact.
  LC_ALL=C tr -d '\200-\277' < "$1" | LC_ALL=C awk -v s="$LINE_LIMIT" '
    /^[ \t]*```/ { f = !f; next }
    !f && length($0) > s { n++; if (length($0) > m) { m = length($0); l = NR } }
    END { if (n > 0) print n, l, m }'
  return 0
}
LL_SEEN=" "
for f in TODOS.md CODEMAP.md CLAUDE.md CHANGELOG.md \
  $(for z in $ZONES; do printf '%s\n' "$z/CODEMAP.md" "$z/CLAUDE.md"; done) \
  $(find_pruned . -name CLAUDE.md -path './*/*' -not -path './.claude/*' | sed 's|^\./||' | sort); do
  [ -f "$f" ] || continue
  case "$LL_SEEN" in *" $f "*) continue ;; esac
  LL_SEEN="$LL_SEEN$f "
  ll="$(long_lines "$f")"
  [ -n "$ll" ] || continue
  read -r ll_n ll_num ll_max <<<"$ll"
  warn "$f: $ll_n line(s) of more than $LINE_LIMIT characters, the longest is line $ll_num ($ll_max characters). Move the proof to a docs/ or archives/ page, the line keeps the fact, its date and a pointer" "$f"
done

# candidate zones: a code directory of 25 files or more, without a map.
# A plain info as long as the root CODEMAP holds its budget or the project is small, a
# warning as soon as it overflows on a medium or large project, because it is the natural
# way out for what overflows.
CM_LINES=0; [ -f CODEMAP.md ] && CM_LINES="$(count_lines CODEMAP.md)"
BASES=""
for d in src lib app packages apps internal cmd services; do [ -d "$d" ] && BASES="$BASES $d"; done
[ -n "$BASES" ] || BASES="."
candidates=0
for base in $BASES; do
  # As pruning: a folder that the list prunes (an Unity Library/, dist/, a CACHEDIR.TAG) is
  # not a candidate, `-not -path X/*` only removes its content and not itself.
  for m in $(find "$base" -mindepth 1 -maxdepth 1 "${PRUNE[@]}" -o -type d -print 2>/dev/null | sort); do
    name="${m#./}"
    case "$(basename "$name")" in .*|docs|"${DOCS_DIR##*/}"|archives|tests|test|scripts|node_modules|__pycache__) continue ;; esac
    [ -f "$name/CODEMAP.md" ] && continue
    case "$BIN_DIRS" in *" ./$name "*) continue ;; esac
    nf="$(find_pruned "$name" -type f | wc -l | tr -d ' ')"
    [ "$nf" -ge 25 ] || continue
    mentions="$(grep -c "$(basename "$name")" CODEMAP.md 2>/dev/null || true)"
    candidates=$((candidates + 1))
    if [ "$SIZE" != petite ] && { [ "$CM_LINES" -gt 300 ] || [ "$SIZE" = grande ]; }; then
      warn "candidate zone: $name, $nf files, cited ${mentions:-0} times in the CODEMAP. Give it its map: ctx-init.sh --zone $name"
    else
      info "possible zone: $name, $nf files, cited ${mentions:-0} times in the CODEMAP"
    fi
  done
done
[ "$candidates" -eq 0 ] && [ -n "$ZONES" ] && ok "each code directory big enough carries its map"

# Rules `.claude/rules/*.md`. A rule without `paths:` loads at every session, like the root
# CLAUDE.md: its weight counts. A `globs:` rule never loads by path, only `paths:` is read,
# so it falls into the previous case.
RULES_LINES=0
RULES_CHARS=0
RULES_NB=0
RULES_LIST=""
if [ -d .claude/rules ]; then
  for r in $(find .claude/rules -type f -name '*.md' 2>/dev/null | LC_ALL=C sort); do
    if fm_key "$r" globs; then
      warn "$r: declares globs:, which Claude Code does not read. Only paths: loads it when a related file is touched. As is, it loads at every session" "$r"
    fi
    if ! fm_key "$r" paths; then
      n="$(count_lines "$r")"
      RULES_LINES=$((RULES_LINES + n))
      RULES_CHARS=$((RULES_CHARS + $(count_chars "$r")))
      RULES_NB=$((RULES_NB + 1))
      RULES_LIST="${RULES_LIST:+$RULES_LIST, }${r#.claude/rules/} ($n)"
    fi
  done
fi
if [ "$RULES_NB" -gt 0 ]; then
  thresholds_of regles-sans-paths 150 200
  if   [ "$RULES_LINES" -gt "$THR_B" ]; then
    block "rules without paths: $RULES_LINES lines loaded by default at every session, blocker threshold $THR_B ($RULES_LIST). Give them a paths:" .claude/rules
  elif [ "$RULES_LINES" -gt "$THR_A" ]; then
    warn "rules without paths: $RULES_LINES lines loaded by default at every session, warning threshold $THR_A ($RULES_LIST). Give them a paths:" .claude/rules
  else
    info "$RULES_NB rule(s) without paths, $RULES_LINES lines loaded by default at every session: $RULES_LIST"
  fi
fi

# `@file` imports of a file: what it loads besides itself. Code blocks and code spans
# import nothing. Paths relative to the importing file.
imports_of() { # <file> -> existing paths from the root, one per line
  local f="$1" dir t
  dir="$(dirname "$f")"
  for t in $(md_no_code "$f" | grep -oE '(^|[[:space:]])@[A-Za-z0-9_./-]+' | sed 's/^[[:space:]]*@//' || true); do
    t="${t%[.,]}"
    case "$t" in */*|*.*) ;; *) continue ;; esac
    case "$t" in /*|~*) continue ;; esac
    normalize "$dir/$t"
    if [ -f "$NORM" ]; then printf '%s\n' "$NORM"; fi
  done
  return 0
}
# All the imports reached from a file, four hops at most, without duplicates.
imports_reached() { # <file>
  local front="$1" all="$1" next f c i=0
  while [ "$i" -lt 4 ] && [ -n "$front" ]; do
    next=""
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      for c in $(imports_of "$f"); do
        if grep -qxF "$c" <<<"$all"; then continue; fi
        all="$all
$c"
        next="${next:+$next
}$c"
      done
    done <<EOT
$front
EOT
    front="$next"
    i=$((i + 1))
  done
  printf '%s\n' "$all" | sed 1d
  return 0
}

# Total resume cost: everything a session loads before the first question. CLAUDE.md, its
# imports, the rules without paths, the resume block, the root map and the last three log
# entries.
c_claude=0; c_imports=0; c_resume=0; c_map=0; c_log=0
# The same cost in characters: k_* is to c_* what characters are to lines.
k_claude=0; k_imports=0; k_resume=0; k_map=0; k_log=0
if [ -f CLAUDE.md ]; then
  c_claude="$(count_lines CLAUDE.md)"; k_claude="$(count_chars CLAUDE.md)"
  for f in $(imports_reached CLAUDE.md); do
    c_imports=$((c_imports + $(count_lines "$f")))
    k_imports=$((k_imports + $(count_chars "$f")))
  done
elif [ -f .claude/CLAUDE.md ]; then
  c_claude="$(count_lines .claude/CLAUDE.md)"; k_claude="$(count_chars .claude/CLAUDE.md)"
  for f in $(imports_reached .claude/CLAUDE.md); do
    c_imports=$((c_imports + $(count_lines "$f")))
    k_imports=$((k_imports + $(count_chars "$f")))
  done
elif [ -f AGENTS.md ]; then
  c_claude="$(count_lines AGENTS.md)"; k_claude="$(count_chars AGENTS.md)"
  for f in $(imports_reached AGENTS.md); do
    c_imports=$((c_imports + $(count_lines "$f")))
    k_imports=$((k_imports + $(count_chars "$f")))
  done
fi
if [ -f TODOS.md ]; then
  c_resume="$(resume_block_lines TODOS.md)"
  if [ "$c_resume" -gt 0 ]; then
    k_resume="$(awk -v re="$RE_BLOCK" '/^## /{ if (inside) exit; if (tolower($0) ~ re) inside=1 } inside' TODOS.md 2>/dev/null | count_chars_stdin)"
  fi
fi
if [ -f CODEMAP.md ]; then c_map="$(count_lines CODEMAP.md)"; k_map="$(count_chars CODEMAP.md)"; fi
if [ -f CHANGELOG.md ]; then
  for n in $(log_entries CHANGELOG.md | sed -n '1,3p' | awk '{print $1}'); do
    c_log=$((c_log + n))
  done
  # The first three entries of the file, from the first dated line over c_log lines.
  if [ "$c_log" -gt 0 ]; then
    log_pattern_of CHANGELOG.md
    jstart="$(grep -nE "$LOG_RE" CHANGELOG.md 2>/dev/null | sed -n '1p' | cut -d: -f1 || true)"
    if [ -n "$jstart" ]; then
      k_log="$(sed -n "${jstart},$((jstart + c_log - 1))p" CHANGELOG.md | count_chars_stdin)"
    fi
  fi
fi
c_total=$((c_claude + c_imports + RULES_LINES + c_resume + c_map + c_log))
k_total=$((k_claude + k_imports + RULES_CHARS + k_resume + k_map + k_log))
c_detail="CLAUDE.md $c_claude, imports $c_imports, rules without paths $RULES_LINES, resume block $c_resume, root map $c_map, last three log entries $c_log"
thresholds_of cout-reprise 600 900
if   [ "$c_total" -gt "$THR_B" ]; then
  block "resume cost: $c_total lines loaded before the first question, blocker threshold $THR_B ($c_detail)" CLAUDE.md
elif [ "$c_total" -gt "$THR_A" ]; then
  warn "resume cost: $c_total lines loaded before the first question, warning threshold $THR_A ($c_detail)" CLAUDE.md
else
  ok "resume cost: $c_total lines ($c_detail)"
fi
# The same sum in characters: a hundred per budget line, so 60,000 and 90,000. A map of 191
# lines that weighs 126,000 characters passes the line budget without passing this one.
# Tokens (characters / 4, rounded) are only an order of magnitude, in the message only.
k_detail="CLAUDE.md $k_claude, imports $k_imports, rules without paths $RULES_CHARS, resume block $k_resume, root map $k_map, last three log entries $k_log"
k_tokens=$(((k_total + 2) / 4))
thresholds_of car-cout-reprise 60000 90000
if   [ "$k_total" -gt "$THR_B" ]; then
  block "resume cost: $k_total characters (about $k_tokens tokens) loaded before the first question, blocker threshold $THR_B ($k_detail)" CLAUDE.md
elif [ "$k_total" -gt "$THR_A" ]; then
  warn "resume cost: $k_total characters (about $k_tokens tokens) loaded before the first question, warning threshold $THR_A ($k_detail)" CLAUDE.md
elif [ "$THR_A" -gt 0 ] && [ "$k_total" -ge $((THR_A * 95 / 100)) ]; then
  # Just under the warning: today's CHANGELOG entry already counts in the last three, so a
  # cut made before writing it measures too high and the next pass crosses the threshold again.
  info "resume cost at $((k_total * 100 / THR_A))% of the warn threshold ($k_total of $THR_A characters): today's CHANGELOG entry counts in the last three, write it before cutting"
fi

# Ratchet `ajourne:`. The file must no longer grow beyond its frozen value, and the entry
# must leave as soon as it goes back under its warning threshold.
if [ -n "$DEFERRED" ]; then
  while IFS= read -r e; do
    trim "$e"; e="${TRIM#./}"
    [ -n "$e" ] || continue
    ajf=""; ajn=""; ajd=""
    case "$e" in
      *=*@*)
        trim "${e%%=*}"; ajf="$TRIM"
        trim "${e#*=}"; rest="$TRIM"
        trim "${rest%%@*}"; ajn="$TRIM"
        trim "${rest#*@}"; ajd="$TRIM" ;;
    esac
    case "$ajn" in ''|*[!0-9]*) ajn="" ;; esac
    if [ -z "$ajf" ] || [ -z "$ajn" ] || [ -z "$ajd" ]; then
      warn "ajourne: the entry « $e » is unreadable, the form is file=lines@YYYY-MM-DD" "$(conv_find)"
      continue
    fi
    # With no root CLAUDE.md, the rules live in .claude/CLAUDE.md and the deferral targets it.
    if [ ! -f "$ajf" ] && ! { [ "$ajf" = CLAUDE.md ] && [ -f .claude/CLAUDE.md ]; }; then
      warn "ajourne: $ajf does not exist, remove the entry $ajf=$ajn@$ajd" "$ajf"
      continue
    fi
    # A CLAUDE.md reduced to a redirect carries nothing: the deferral targets the rules, so
    # the target file, like the measure above.
    ajm="$ajf"; ajnote=""
    if [ "$ajf" = CLAUDE.md ] && [ ! -f CLAUDE.md ] && [ -f .claude/CLAUDE.md ]; then
      ajm=.claude/CLAUDE.md; ajnote=" Measured file: .claude/CLAUDE.md, which carries the rules of CLAUDE.md."
    elif [ "$ajf" = CLAUDE.md ] && [ -n "$CLAUDE_REDIRECT" ] && [ -f "$CLAUDE_REDIRECT" ]; then
      ajm="$CLAUDE_REDIRECT"; ajnote=" Measured file: $CLAUDE_REDIRECT, which carries the rules of CLAUDE.md."
    fi
    n="$(count_lines "$ajm")"
    defaults_of "$ajf"
    thresholds_of "$ajf" "$DA" "$DB"
    if [ "$n" -gt "$ajn" ]; then
      block "$ajf: $n lines, more than its deferral ($ajn lines since $ajd). A frozen overshoot no longer grows. Cut at least down to $ajn lines.$ajnote" "$ajf"
    elif [ "$DA" -gt 0 ] && [ "$n" -le "$THR_A" ]; then
      warn "$ajf: $n lines, back under its warning threshold ($THR_A). Remove the ajourne entry $ajf=$ajn@$ajd.$ajnote" "$ajf"
    else
      days_since "$ajd"; jr="$DAYS"
      info "$ajf: $n lines, deferred at $ajn since $ajd${jr:+ ($jr days)}. It must no longer grow.$ajnote" "$ajf"
    fi
  done <<EOT
$(printf '%s\n' "$DEFERRED" | tr ',' '\n')
EOT
fi

# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
